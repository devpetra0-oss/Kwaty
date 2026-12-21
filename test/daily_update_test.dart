import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/data/services/daily_parse.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _cols = [
  'month', 'day', 'verse', 'verse_ref', 'nd_verse', 'nd_ref', 'meditation', //
  'exercise', 'father', 'father_by', 'question', 'answer', 'prayer',
  'info_title', 'info', 'thought',
];

void main() {
  final v59 = File('tool/db/sources/Daily_v59.xml').readAsStringSync();

  setUpAll(() {
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    DailyStore.factoryOverride = databaseFactoryFfi;
    DailyStore.pathOverride = inMemoryDatabasePath;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DailyStore.reset();
  });

  test(
    'Dart parser gives the same rows as the Node build (content.db)',
    () async {
      final rows = parseDailyXml(v59);
      expect(rows, hasLength(365));
      final db = await databaseFactoryFfi.openDatabase(
        File('assets/db/content.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final built = await db.query('daily', orderBy: 'month, day');
      await db.close();
      expect(rows.length, built.length);
      for (var i = 0; i < rows.length; i++) {
        for (final c in _cols) {
          expect(
            rows[i][c],
            built[i][c],
            reason: '${built[i]['month']}/${built[i]['day']} $c',
          );
        }
      }
    },
  );

  http.Client server({
    required int version,
    String? xml,
    int xmlStatus = 200,
    List<String>? hits,
  }) => MockClient((req) async {
    // The path under the server root (the live server sits under a
    // sub-path, /kwaty/public/).
    final path = req.url.path.replaceFirst(DailyUpdater.serverRoot.path, '/');
    hits?.add(path);
    if (path == '/daily/version.json') {
      return http.Response(
        jsonEncode({'version': version, 'url': '/daily/new.xml'}),
        200,
      );
    }
    if (path == '/daily/new.xml') {
      return http.Response.bytes(utf8.encode(xml ?? ''), xmlStatus);
    }
    return http.Response('', 404);
  });

  // v59 with day 1/1 changed, to see which content is read.
  final v60 = v59.replaceFirst(
    RegExp(r'<Verse>[^<]*</Verse>'),
    '<Verse>آية جديدة من السيرفر "(يو 3: 16)"</Verse>',
  );

  test('newer version → downloads, and DailyDb reads it', () async {
    final hits = <String>[];
    final r = await DailyUpdater.check(
      client: server(version: 60, xml: v60, hits: hits),
    );
    expect(r, DailyUpdateResult.updated);
    expect(hits, ['/daily/version.json', '/daily/new.xml']);
    expect(await DailyStore.version(), 60);
    final c = await DailyDb.forDate(DateTime(2027, 1, 1));
    expect(c!.verse, 'آية جديدة من السيرفر');
    expect(c.verseRef, 'يو 3 : 16');

    // Same version again → nothing downloaded.
    hits.clear();
    final again = await DailyUpdater.check(
      force: true,
      client: server(version: 60, xml: v60, hits: hits),
    );
    expect(again, DailyUpdateResult.upToDate);
    expect(hits, ['/daily/version.json']);
  });

  test('bundled version or older → no download', () async {
    final hits = <String>[];
    expect(
      await DailyUpdater.check(client: server(version: 59, hits: hits)),
      DailyUpdateResult.upToDate,
    );
    expect(hits, ['/daily/version.json']);
    expect(await DailyStore.hasContent(), isFalse);
  });

  test('checked recently → skipped until the interval passes', () async {
    await DailyUpdater.check(client: server(version: 59));
    final hits = <String>[];
    expect(
      await DailyUpdater.check(client: server(version: 60, hits: hits)),
      DailyUpdateResult.skipped,
    );
    expect(hits, isEmpty);
  });

  test('offline / broken file → keeps current content', () async {
    final offline = MockClient((_) async => throw const SocketException('x'));
    expect(await DailyUpdater.check(client: offline), DailyUpdateResult.failed);
    expect(
      await DailyUpdater.check(client: server(version: 60, xmlStatus: 404)),
      DailyUpdateResult.failed,
    );
    expect(
      await DailyUpdater.check(
        client: server(version: 60, xml: '<Margerges></Margerges>'),
      ),
      DailyUpdateResult.failed,
    );
    expect(await DailyStore.hasContent(), isFalse);
    // Still the bundled v59.
    final c = await DailyDb.forDate(DateTime(2027, 1, 1));
    expect(c!.verseRef, 'مز 67 : 1');
  });

  test(
    'live server: version.json is reachable',
    () async {
      final res = await http.get(DailyUpdater.versionUrl);
      expect(res.statusCode, 200, reason: '${DailyUpdater.versionUrl}');
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
      expect(j['version'], isA<int>());
      final xml = await http.get(DailyUpdater.at(j['url'] as String));
      expect(xml.statusCode, 200);
      expect(
        parseDailyXml(utf8.decode(xml.bodyBytes)).length,
        greaterThan(300),
      );
    },
    skip: Platform.environment['LIVE_API'] == null ? 'set LIVE_API=1' : false,
  );
}
