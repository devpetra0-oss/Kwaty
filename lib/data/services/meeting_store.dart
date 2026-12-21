import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// A hymn meeting (اجتماع ترانيم): details + ordered hymn ids.
/// Kept on the phone; shared with others through a QR code that carries the
/// same data (see [MeetingShare]). [code] is set when the meeting is also
/// on the server, so attendees can follow the hymn the host is on.
class Meeting {
  final String id; // local id
  String name;
  int type; // index in MeetingDraft.types
  DateTime date; // day only
  int minutes; // time of day
  String place;
  String notes;
  int color; // index in MeetingDraft.colors
  List<int> hymns;

  /// Whether I created it (the host) or joined it.
  bool mine;

  /// Host moves the hymns for everyone (needs [code]).
  bool hostControls;

  /// Server code (e.g. "7K3F") and the host's secret for changing it.
  String? code;
  String? hostToken;

  /// The meeting's permanent id, put in the QR from the start — so
  /// attendees who scanned it offline can still find it on the server once
  /// the host gets online (before there's a [code]). For my meetings it is
  /// [uidForToken] of [hostToken]: the server checks that, so nobody who
  /// only has the QR can create the meeting first and take the host's place.
  String? uid;

  /// Host side: changes not on the server yet (offline) — sent on retry.
  bool needsPublish;
  bool pendingCurrent;

  /// Host side: a create was already sent once. If it's sent again the
  /// server answers with the meeting as first created (the first answer was
  /// lost), so the latest details are sent right after with an update.
  bool createTried;

  /// Index in [hymns] being sung now (last known).
  int current;

  DateTime createdAt;

  Meeting({
    String? id,
    required this.name,
    this.type = 0,
    required this.date,
    this.minutes = 19 * 60,
    this.place = '',
    this.notes = '',
    this.color = 0,
    List<int>? hymns,
    this.mine = true,
    this.hostControls = true,
    this.code,
    this.hostToken,
    String? uid,
    this.needsPublish = false,
    this.pendingCurrent = false,
    this.createTried = false,
    this.current = 0,
    DateTime? createdAt,
  }) : id = id ?? newId(),
       hymns = hymns ?? [],
       createdAt = createdAt ?? DateTime.now() {
    if (mine) {
      hostToken ??= newToken();
      // Always from the token (older versions stored a random uid here).
      this.uid = uidForToken(hostToken!);
    } else {
      this.uid = uid;
    }
  }

  /// The server's rule: first 22 chars of base64url(sha256(token)).
  /// uidForToken('0123456789abcdef0123456789abcdef') == 'PrG9Q5lH63YpmOVmzMLgmc'
  static String uidForToken(String token) => base64Url
      .encode(sha256.convert(utf8.encode(token)).bytes)
      .replaceAll('=', '')
      .substring(0, 22);

  /// New token + uid (the server said the uid belongs to another meeting).
  void newIdentity() {
    hostToken = newToken();
    uid = uidForToken(hostToken!);
    code = null;
    createTried = false;
  }

  /// The host's secret, made on the phone (so a retried create is safe).
  static String newToken() {
    final r = Random.secure();
    const abc =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(48, (_) => abc[r.nextInt(abc.length)]).join();
  }

  static String newId() {
    final r = Random();
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
        '${r.nextInt(1 << 30).toRadixString(36)}';
  }

  DateTime get startsAt =>
      DateTime(date.year, date.month, date.day, minutes ~/ 60, minutes % 60);

  /// Upcoming until the end of its day.
  bool get upcoming =>
      !DateTime(date.year, date.month, date.day + 1).isBefore(DateTime.now());

  /// On the server already (has a join code) and the host moves the hymns.
  bool get live => code != null && hostControls;

  /// How to find it on the server: the code, or the uid before there's one.
  String? get remoteKey => code ?? uid;

  String get dateKey =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  String get timeKey =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  static DateTime? parseDate(Object? s) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch('${s ?? ''}');
    if (m == null) return null;
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  static int? parseTime(Object? s) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch('${s ?? ''}');
    if (m == null) return null;
    final h = int.parse(m[1]!), mi = int.parse(m[2]!);
    if (h > 23 || mi > 59) return null;
    return h * 60 + mi;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'date': dateKey,
    'time': timeKey,
    'place': place,
    'notes': notes,
    'color': color,
    'hymns': hymns,
    'mine': mine,
    'host_controls': hostControls,
    'code': code,
    'host_token': hostToken,
    'uid': uid,
    'needs_publish': needsPublish,
    'pending_current': pendingCurrent,
    'create_tried': createTried,
    'current': current,
    'created_at': createdAt.toIso8601String(),
  };

  factory Meeting.fromJson(Map<String, Object?> j) => Meeting(
    id: j['id'] as String?,
    name: j['name'] as String? ?? '',
    type: (j['type'] as num?)?.toInt() ?? 0,
    date: parseDate(j['date']) ?? DateTime.now(),
    minutes: parseTime(j['time']) ?? 19 * 60,
    place: j['place'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    color: (j['color'] as num?)?.toInt() ?? 0,
    hymns: [
      for (final h in (j['hymns'] as List? ?? const []))
        if (h is num) h.toInt(),
    ],
    mine: j['mine'] as bool? ?? true,
    hostControls: j['host_controls'] as bool? ?? true,
    code: j['code'] as String?,
    hostToken: j['host_token'] as String?,
    uid: j['uid'] as String?,
    needsPublish: j['needs_publish'] as bool? ?? false,
    pendingCurrent: j['pending_current'] as bool? ?? false,
    createTried: j['create_tried'] as bool? ?? false,
    current: (j['current'] as num?)?.toInt() ?? 0,
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  Meeting copy() => Meeting.fromJson(toJson());
}

/// What the QR code holds — plain JSON, readable without internet:
/// `{"quwwati":1,"n":"اجتماع الشباب","h":[12,5,880],"d":"2026-11-20",
///   "t":"19:00","y":0,"c":0,"p":"…","o":"…","k":"7K3F","l":1}`
/// n name · h hymn ids in order · d date · t time · y type · c color ·
/// p place · o notes · k server code (only when online) · l host moves hymns
/// · i the meeting's permanent id (always, so offline QRs can go live later).
class MeetingShare {
  MeetingShare._();

  static const version = 1;

  static String encode(Meeting m) => jsonEncode({
    'quwwati': version,
    'n': m.name,
    'h': m.hymns,
    'd': m.dateKey,
    't': m.timeKey,
    if (m.type != 0) 'y': m.type,
    if (m.color != 0) 'c': m.color,
    if (m.place.isNotEmpty) 'p': m.place,
    if (m.notes.isNotEmpty) 'o': m.notes,
    if (m.code != null) 'k': m.code,
    if (m.uid != null) 'i': m.uid,
    'l': m.hostControls ? 1 : 0,
  });

  /// A joined copy (not mine), or null when [raw] isn't a meeting QR.
  static Meeting? decode(String raw) {
    Object? j;
    try {
      j = jsonDecode(raw.trim());
    } catch (_) {
      return null;
    }
    if (j is! Map || j['quwwati'] is! num) return null;
    final ids = j['h'];
    final name = j['n'];
    if (ids is! List || name is! String || name.trim().isEmpty) return null;
    final code = j['k'];
    final uid = j['i'];
    return Meeting(
      name: name.trim(),
      hymns: [
        for (final h in ids)
          if (h is num) h.toInt(),
      ],
      date: Meeting.parseDate(j['d']) ?? DateTime.now(),
      minutes: Meeting.parseTime(j['t']) ?? 19 * 60,
      type: (j['y'] as num?)?.toInt() ?? 0,
      color: (j['c'] as num?)?.toInt() ?? 0,
      place: j['p'] is String ? j['p'] as String : '',
      notes: j['o'] is String ? j['o'] as String : '',
      code: code is String && code.isNotEmpty ? code.toUpperCase() : null,
      uid: uid is String && uid.isNotEmpty ? uid : null,
      hostControls: j['l'] != 0,
      mine: false,
    );
  }
}

/// Meetings and favourite hymns, in `meetings.db` (writable).
class MeetingsDb {
  MeetingsDb._();

  @visibleForTesting
  static DatabaseFactory? factoryOverride;
  @visibleForTesting
  static String? pathOverride;

  /// Bumped after every write.
  static final changes = ValueNotifier<int>(0);

  static Future<Database>? _db;
  static Future<Database> get _open => _db ??= _create().catchError((Object e) {
    _db = null;
    throw e;
  });

  @visibleForTesting
  static Future<void> reset() async {
    final d = _db;
    _db = null;
    if (d != null) await (await d).close();
  }

  static Future<Database> _create() async {
    final f = factoryOverride ?? databaseFactory;
    final path =
        pathOverride ?? p.join(await f.getDatabasesPath(), 'meetings.db');
    return f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE meeting (id TEXT PRIMARY KEY, code TEXT, '
            'json TEXT NOT NULL, updated_at INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE hymn_fav (id INTEGER PRIMARY KEY, created_at INTEGER NOT NULL)',
          );
        },
      ),
    );
  }

  static void _changed() => changes.value++;

  /// Newest first by meeting date.
  static Future<List<Meeting>> all() async {
    final rows = await (await _open).query('meeting');
    final list = [
      for (final r in rows)
        Meeting.fromJson(
          jsonDecode(r['json'] as String) as Map<String, Object?>,
        ),
    ];
    list.sort((a, b) {
      final c = b.startsAt.compareTo(a.startsAt);
      return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  static Future<Meeting?> get(String id) async {
    final rows = await (await _open).query(
      'meeting',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return Meeting.fromJson(
      jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
    );
  }

  static Future<Meeting?> byCode(String code) async {
    final rows = await (await _open).query(
      'meeting',
      where: 'code = ?',
      whereArgs: [code.toUpperCase()],
    );
    if (rows.isEmpty) return null;
    return Meeting.fromJson(
      jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
    );
  }

  static Future<void> save(Meeting m, {bool notify = true}) async {
    await (await _open).insert('meeting', {
      'id': m.id,
      'code': m.code,
      'json': jsonEncode(m.toJson()),
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (notify) _changed();
  }

  /// Saves a meeting someone shared with me; joining the same one again
  /// (same server code, or same name + hymns) updates it instead.
  static Future<Meeting> saveJoined(Meeting m) async {
    Meeting? same;
    if (m.code != null) same = await byCode(m.code!);
    if (same == null && m.uid != null) {
      for (final o in await all()) {
        if (o.uid == m.uid) {
          same = o;
          break;
        }
      }
    }
    if (same == null) {
      for (final o in await all()) {
        if (!o.mine &&
            o.name == m.name &&
            o.dateKey == m.dateKey &&
            listEquals(o.hymns, m.hymns)) {
          same = o;
          break;
        }
      }
    }
    if (same != null && same.mine) return same; // my own QR
    final keep = Meeting.fromJson({
      ...m.toJson(),
      'id': same?.id ?? m.id,
      'current': same?.current ?? m.current,
      'code': m.code ?? same?.code,
      'mine': false,
    });
    await save(keep);
    return keep;
  }

  static Future<void> delete(String id) async {
    await (await _open).delete('meeting', where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  /// My meetings with changes the server hasn't got yet.
  static Future<List<Meeting>> pending() async => [
    for (final m in await all())
      if (m.mine && (m.needsPublish || m.pendingCurrent)) m,
  ];

  /// Hymns used in earlier meetings of mine (for «اتقالت قبل كده»).
  static Future<List<int>> sungBefore() async {
    final out = <int>[];
    for (final m in await all()) {
      for (final h in m.hymns) {
        if (!out.contains(h)) out.add(h);
      }
    }
    return out;
  }

  static Future<List<int>> favoriteHymns() async {
    final rows = await (await _open).query(
      'hymn_fav',
      orderBy: 'created_at DESC',
    );
    return [for (final r in rows) r['id'] as int];
  }

  static Future<bool> isFavorite(int hymn) async => (await (await _open).query(
    'hymn_fav',
    where: 'id = ?',
    whereArgs: [hymn],
  )).isNotEmpty;

  /// Returns the new state.
  static Future<bool> toggleFavorite(int hymn) async {
    final db = await _open;
    final n = await db.delete('hymn_fav', where: 'id = ?', whereArgs: [hymn]);
    if (n == 0) {
      await db.insert('hymn_fav', {
        'id': hymn,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    _changed();
    return n == 0;
  }
}
