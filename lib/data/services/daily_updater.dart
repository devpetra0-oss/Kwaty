import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/constants/endpoints.dart';
import 'daily_parse.dart';

/// Daily content downloaded from the server, kept in `daily_remote.db`
/// (writable). When it has rows, [DailyDb] reads from it instead of the
/// Daily.xml v59 bundled in content.db.
class DailyStore {
  DailyStore._();

  @visibleForTesting
  static DatabaseFactory? factoryOverride;
  @visibleForTesting
  static String? pathOverride;

  /// Bumped after new content is saved, so screens can reload.
  static final changes = ValueNotifier<int>(0);

  static Future<Database>? _db;
  static Future<Database> get db => _db ??= _open().catchError((Object e) {
    _db = null; // try again next time
    throw e;
  });

  @visibleForTesting
  static Future<void> reset() async {
    final d = _db;
    _db = null;
    _hasRows = null;
    if (d != null) await (await d).close();
  }

  static Future<Database> _open() async {
    final f = factoryOverride ?? databaseFactory;
    final path =
        pathOverride ?? p.join(await f.getDatabasesPath(), 'daily_remote.db');
    return f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''CREATE TABLE daily (
            month INTEGER NOT NULL, day INTEGER NOT NULL,
            verse TEXT, verse_ref TEXT, nd_verse TEXT, nd_ref TEXT,
            meditation TEXT, exercise TEXT, father TEXT, father_by TEXT,
            question TEXT, answer TEXT, prayer TEXT,
            info_title TEXT, info TEXT, thought TEXT,
            PRIMARY KEY (month, day)) WITHOUT ROWID''');
          await db.execute(
            'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)',
          );
        },
      ),
    );
  }

  static bool? _hasRows;

  /// Whether downloaded content exists (cached).
  static Future<bool> hasContent() async {
    if (_hasRows != null) return _hasRows!;
    final r = await (await db).rawQuery('SELECT 1 FROM daily LIMIT 1');
    return _hasRows = r.isNotEmpty;
  }

  static Future<Map<String, Object?>?> day(int month, int dayOfMonth) async {
    final rows = await (await db).query(
      'daily',
      where: 'month = ? AND day = ?',
      whereArgs: [month, dayOfMonth],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Every downloaded day's verses (for «آية تيك آواي»).
  static Future<List<Map<String, Object?>>> all() async => (await db).query(
    'daily',
    columns: ['verse', 'verse_ref', 'nd_verse', 'nd_ref'],
  );

  /// Version of the downloaded content, or null when there is none.
  static Future<int?> version() async {
    final r = await (await db).query(
      'meta',
      where: 'key = ?',
      whereArgs: ['version'],
    );
    return r.isEmpty ? null : int.tryParse('${r.first['value']}');
  }

  /// Replaces all downloaded content in one transaction.
  static Future<void> replace(
    int version,
    List<Map<String, Object?>> rows,
  ) async {
    await (await db).transaction((tx) async {
      await tx.delete('daily');
      final b = tx.batch();
      for (final r in rows) {
        b.insert('daily', r, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      b.insert('meta', {
        'key': 'version',
        'value': '$version',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await b.commit(noResult: true);
    });
    _hasRows = rows.isNotEmpty;
    changes.value++;
  }
}

/// Result of one [DailyUpdater.check].
enum DailyUpdateResult { updated, upToDate, skipped, failed }

/// Checks the server for newer daily content and downloads it.
///
/// The server holds two static files in Laravel's `public/daily/`:
/// - `version.json`: `{ "version": 60, "url": "/daily/xxx.xml" }`
/// - the Daily.xml file the url points to (same format as the old app's).
///
/// Runs quietly at launch and when the app comes back, at most every
/// [interval]. With no internet nothing changes: the app keeps what it has.
class DailyUpdater with WidgetsBindingObserver {
  DailyUpdater._();
  static final _instance = DailyUpdater._();

  /// Version of the Daily.xml bundled in content.db.
  static const bundledVersion = 59;
  static const interval = Duration(hours: 6);
  static const _checkedKey = 'daily_checked_at';

  /// Server root: the API base without `/api/v1`, keeping any sub-path
  /// (e.g. https://margerges-church.com/kwaty/public/).
  static Uri get serverRoot {
    final u = Uri.parse(Endpoints.baseUrl);
    var p = u.path.replaceFirst(RegExp(r'/api/v\d+/?$'), '');
    if (!p.endsWith('/')) p = '$p/';
    return u.replace(path: p, query: null, fragment: null);
  }

  /// [path] under the server root ('/daily/x.xml' and 'daily/x.xml' alike;
  /// a full URL stays as it is).
  static Uri at(String path) =>
      serverRoot.resolve(path.startsWith('/') ? path.substring(1) : path);

  static Uri get versionUrl => at('daily/version.json');

  static bool _started = false;
  static Future<DailyUpdateResult>? _running;

  /// Call once from main().
  static void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);
    unawaited(check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  /// [force] ignores [interval].
  static Future<DailyUpdateResult> check({
    bool force = false,
    http.Client? client,
  }) => _running ??= _check(force, client).whenComplete(() => _running = null);

  static Future<DailyUpdateResult> _check(
    bool force,
    http.Client? client,
  ) async {
    final c = client ?? http.Client();
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = DateTime.tryParse(prefs.getString(_checkedKey) ?? '');
      if (!force &&
          last != null &&
          DateTime.now().difference(last) < interval) {
        return DailyUpdateResult.skipped;
      }

      final res = await c
          .get(versionUrl, headers: {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        debugPrint('daily: version.json → ${res.statusCode}');
        return DailyUpdateResult.failed;
      }
      final info = jsonDecode(utf8.decode(res.bodyBytes));
      final version = info is Map ? int.tryParse('${info['version']}') : null;
      final url = info is Map ? info['url'] as String? : null;
      if (version == null || url == null || url.isEmpty) {
        debugPrint('daily: bad version.json');
        return DailyUpdateResult.failed;
      }

      final have = await DailyStore.version() ?? bundledVersion;
      if (version <= have) {
        await prefs.setString(_checkedKey, DateTime.now().toIso8601String());
        return DailyUpdateResult.upToDate;
      }

      final xmlRes = await c.get(at(url)).timeout(const Duration(seconds: 60));
      if (xmlRes.statusCode != 200) {
        debugPrint('daily: $url → ${xmlRes.statusCode}');
        return DailyUpdateResult.failed;
      }
      final xml = utf8.decode(xmlRes.bodyBytes, allowMalformed: true);
      final rows = await compute(parseDailyXml, xml);
      // A broken or partial file must not replace good content.
      if (rows.length < 300) {
        debugPrint('daily: only ${rows.length} days in $url — ignored');
        return DailyUpdateResult.failed;
      }
      await DailyStore.replace(version, rows);
      await prefs.setString(_checkedKey, DateTime.now().toIso8601String());
      debugPrint('daily: updated to v$version (${rows.length} days)');
      return DailyUpdateResult.updated;
    } catch (e) {
      debugPrint('daily: check failed: $e');
      return DailyUpdateResult.failed;
    } finally {
      if (client == null) c.close();
    }
  }
}
