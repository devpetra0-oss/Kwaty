import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/hymn_db.dart';
import 'package:quwwati/data/services/meeting_live.dart';
import 'package:quwwati/data/services/meeting_store.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:quwwati/presentation/screens/meetings/meetings_common.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  const families = {
    'Almarai': ['Light', 'Regular', 'Bold', 'ExtraBold'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final w in e.value) {
      final bytes = File('assets/fonts/${e.key}-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// In-memory stand-in for the server's meetings API, following the backend's
/// contract (docs/meetings_api.md + the backend's «التحديث ٢» notes).
/// [v2] = current backend (uid from token, idempotent create, lookup by
/// code or uid, hymn_id correction); false acts like the first version.
class FakeMeetingServer {
  FakeMeetingServer({this.v2 = true});
  final bool v2;
  final meetings = <String, Map<String, dynamic>>{};
  final calls = <String>[];
  bool online = true;

  Map<String, dynamic>? find(String key) {
    if (key.length == 4) return meetings[key.toUpperCase()];
    if (!v2) return null;
    for (final m in meetings.values) {
      if (m['uid'] == key) return m; // uid is case-sensitive
    }
    return null;
  }

  late final client = MockClient((req) async {
    calls.add('${req.method} ${req.url.path}');
    if (!online) throw const SocketException('offline');
    final path = req.url.path.replaceFirst(RegExp(r'^.*/api/v1'), '');
    final body = req.body.isEmpty ? null : jsonDecode(req.body);
    http.Response json(Object o, [int s = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(o)),
      s,
      headers: {'content-type': 'application/json'},
    );
    http.Response invalid(String field, String msg) => json({
      'message': msg,
      'errors': {
        field: [msg],
      },
    }, 422);
    Map<String, dynamic> created(Map<String, dynamic> mt) => {
      'data': {
        'code': mt['code'],
        'host_token': mt['tok'],
        'current': mt['current'],
      },
    };

    if (req.method == 'POST' && path == '/meetings') {
      final hymns = (body['hymns'] as List?) ?? const [];
      if (hymns.isEmpty) {
        return invalid('hymns', 'The hymns field is required.');
      }
      final uid = body['uid'] as String?;
      final tok = body['host_token'] as String?;
      if (v2 && uid != null) {
        if (tok == null || Meeting.uidForToken(tok) != uid) {
          return invalid('uid', 'uid does not belong to host_token.');
        }
        final same = find(uid);
        if (same != null) {
          if (same['tok'] != tok) return json({'message': 'Conflict.'}, 409);
          return json(created(same)); // repeated create: 200, data unchanged
        }
      }
      final code = 'K${meetings.length + 1}AB'.substring(0, 4);
      var current = v2 ? (body['current'] as int? ?? 0) : 0;
      if (current >= hymns.length) current = 0;
      final mt = meetings[code] = {
        ...body,
        'code': code,
        'current': current,
        'tok': v2 ? (tok ?? 'secret') : 'secret',
      }..remove('host_token');
      if (!v2) mt.remove('uid');
      return json(created(mt), 201);
    }

    final m = RegExp(r'^/meetings/([\w-]+)(/current)?$').firstMatch(path);
    final mt = m == null ? null : find(m[1]!);
    if (mt == null) return json({'message': 'Not found.'}, 404);
    final host = req.headers['X-Host-Token'] ?? req.headers['x-host-token'];
    if (req.method == 'PUT' && host != mt['tok']) {
      return json({'message': 'Forbidden.'}, 403);
    }
    final hymns = (mt['hymns'] as List).cast<int>();
    Map<String, dynamic> currentData() => {
      'data': {
        'current': mt['current'],
        'hymn_id': hymns.isEmpty ? null : hymns[mt['current'] as int],
        if (v2) 'code': mt['code'],
      },
    };

    if (m![2] == null) {
      if (req.method == 'PUT') {
        final b = Map<String, dynamic>.of(body as Map<String, dynamic>)
          ..remove('uid')
          ..remove('host_token')
          ..remove('current');
        mt.addAll(b);
        if ((mt['current'] as int) >= (mt['hymns'] as List).length) {
          mt['current'] = 0;
        }
      }
      return json({
        'data': {...mt}..remove('tok'),
      });
    }

    if (req.method == 'PUT') {
      var i = body['current'] as int;
      final id = body['hymn_id'] as int?;
      if (v2 && id != null && (i >= hymns.length || hymns[i] != id)) {
        i = hymns.indexOf(id);
        if (i < 0) {
          return invalid('hymn_id', 'The hymn is not in this meeting.');
        }
      }
      if (i < 0 || i >= hymns.length) {
        return invalid('current', 'The current field is out of range.');
      }
      mt['current'] = i;
    }
    return json(currentData());
  });
}

final _phones = <String, String>{};

/// Switches the local DB, as if on another phone.
Future<void> phone(String name) async {
  await MeetingsDb.reset();
  MeetingsDb.pathOverride = _phones[name] ??=
      '${Directory.systemTemp.createTempSync('meet').path}/meetings.db';
  await MeetingsDb.all();
}

void main() {
  setUp(_phones.clear);

  setUpAll(() async {
    await _loadFonts();
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    MeetingsDb.factoryOverride = databaseFactoryFfi;
    // Open the DBs in the real zone; widget tests run in a fake one.
    await HymnDb.get(1);
    // These tests run the HTTP backend (polled); Firestore is in
    // meeting_watch_test.dart.
    MeetingFollower.polling = true;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await phone('a');
  });

  group('hymns.db', () {
    test('all 1,972 hymns from the old app, by letter', () async {
      expect(await HymnDb.all(), hasLength(1972));
      final alef = await HymnDb.byLetter('أ');
      expect(alef.first.title, 'أبارك الرب');
      expect(alef.every((h) => h.letter == 'أ'), isTrue);
      expect(await HymnDb.letters(), contains('ي'));
    });

    test('lyrics split into stanzas and chorus', () async {
      final s = await HymnDb.sections(3); // أبانا قد خارت
      expect(s.map((x) => x.chorus).toList(), [false, true, false, false]);
      expect(s[0].lines.first, 'أبانا قد خارت قوانا وشبعنا ذلاً وهواناً');
      expect(s[1].lines, hasLength(4));
      expect(hymnLine('(اترك كل شيء)2'), '(اترك كل شيء) ×٢');
    });

    test('search by title first, then by words in the lyrics', () async {
      final r = await HymnDb.search('ابانا');
      expect(r.first.title, startsWith('أبانا'));
      final byWords = await HymnDb.search('ها انا صانع امرا جديدا');
      expect(byWords.map((h) => h.id), contains(3));
      expect(await HymnDb.byIds([15, 3, 999999, 1]), [
        const Hymn(15, '', ''),
        const Hymn(3, '', ''),
        const Hymn(1, '', ''),
      ]);
    });
  });

  group('QR', () {
    test('round trip keeps hymns in order', () {
      final m = Meeting(
        name: 'اجتماع شباب الجمعة',
        date: DateTime(2026, 11, 20),
        minutes: 19 * 60 + 30,
        hymns: [880, 3, 15],
        place: 'القاعة الكبيرة',
        type: 2,
        color: 1,
        code: '7K3F',
      );
      final raw = MeetingShare.encode(m);
      expect(jsonDecode(raw)['h'], [880, 3, 15]);
      final j = MeetingShare.decode(raw)!;
      expect(j.name, m.name);
      expect(j.hymns, [880, 3, 15]);
      expect(j.dateKey, '2026-11-20');
      expect(j.timeKey, '19:30');
      expect((
        j.place,
        j.type,
        j.color,
        j.code,
      ), m.place == j.place ? ('القاعة الكبيرة', 2, 1, '7K3F') : null);
      expect(j.mine, isFalse);
      expect(j.live, isTrue);
    });

    test('ignores codes that are not ours', () {
      expect(MeetingShare.decode('https://example.com'), isNull);
      expect(MeetingShare.decode('{"n":"x","h":[1]}'), isNull);
      expect(MeetingShare.decode('{"quwwati":1,"n":"","h":[1]}'), isNull);
    });

    test('a 40-hymn meeting still fits in one QR', () {
      final m = Meeting(
        name: 'مؤتمر الشباب ' * 3,
        date: DateTime(2026, 1, 1),
        hymns: List.generate(40, (i) => 1900 + i),
        notes: 'هنبدأ بصلاة وبعدها الترانيم ' * 4,
        code: 'ABCD',
      );
      final qr = QrValidator.validate(
        data: MeetingShare.encode(m),
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      expect(qr.status, QrValidationStatus.valid);
    });
  });

  group('MeetingsDb', () {
    test('saves, lists newest first, joins without duplicates', () async {
      await MeetingsDb.save(
        Meeting(name: 'قديم', date: DateTime(2026, 1, 1), hymns: [1]),
      );
      await MeetingsDb.save(
        Meeting(name: 'جديد', date: DateTime(2026, 12, 1), hymns: [2, 3]),
      );
      expect((await MeetingsDb.all()).map((m) => m.name), ['جديد', 'قديم']);

      final shared = MeetingShare.decode(
        MeetingShare.encode(
          Meeting(name: 'ضيف', date: DateTime(2026, 6, 1), hymns: [5]),
        ),
      )!;
      final a = await MeetingsDb.saveJoined(shared);
      final b = await MeetingsDb.saveJoined(
        MeetingShare.decode(MeetingShare.encode(shared))!,
      );
      expect(b.id, a.id);
      expect(await MeetingsDb.all(), hasLength(3));
      expect(await MeetingsDb.sungBefore(), [2, 3, 5, 1]);
    });

    test('favourite hymns', () async {
      expect(await MeetingsDb.toggleFavorite(12), isTrue);
      expect(await MeetingsDb.isFavorite(12), isTrue);
      expect(await MeetingsDb.favoriteHymns(), [12]);
      expect(await MeetingsDb.toggleFavorite(12), isFalse);
      expect(await MeetingsDb.favoriteHymns(), isEmpty);
    });
  });

  group('live', () {
    late FakeMeetingServer server;
    setUp(() {
      server = FakeMeetingServer();
      MeetingLive.api = () => ApiService(client: server.client);
    });

    test('host publishes → code; moving the hymn reaches attendees', () async {
      final host = Meeting(
        name: 'اجتماع',
        date: DateTime(2026, 11, 20),
        hymns: [3, 15, 1],
      );
      await MeetingLive.publish(host);
      expect(host.code, isNotNull);
      expect(server.meetings[host.code]!['tok'], host.hostToken);
      expect((await MeetingsDb.get(host.id))!.code, host.code);

      // On the same phone, scanning my own QR opens my meeting.
      final own = await MeetingsDb.saveJoined(
        MeetingShare.decode(MeetingShare.encode(host))!,
      );
      expect((own.id, own.mine), (host.id, true));

      // Attendee (another phone) scans the QR, which now has the code.
      await phone('b');
      final guest = await MeetingsDb.saveJoined(
        MeetingShare.decode(MeetingShare.encode(host))!,
      );
      final f = MeetingFollower(guest);
      expect(f.active, isTrue);

      await phone('a');
      await MeetingLive.setCurrent(host, 2);
      expect(server.meetings[host.code]!['current'], 2);
      await phone('b');
      f.start();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(f.current.value, 2);
      expect(f.connected.value, isTrue);
      f.dispose();

      // Joining by typing the code.
      final byCode = await MeetingLive.joinByCode(host.code!.toLowerCase());
      expect(byCode.id, guest.id);
      expect(byCode.hymns, [3, 15, 1]);
    });

    test('offline: meeting is still saved, just without a code', () async {
      server.online = false;
      final host = Meeting(name: 'اجتماع', date: DateTime.now(), hymns: [1]);
      await MeetingLive.publish(host);
      expect(host.code, isNull);
      expect(await MeetingsDb.get(host.id), isNotNull);
      expect(MeetingFollower(host).active, isFalse);
    });

    test('wrong token cannot move the hymns', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [1, 2]);
      await MeetingLive.publish(host);
      host.hostToken = 'nope';
      await MeetingLive.setCurrent(host, 1); // fails quietly
      expect(server.meetings[host.code]!['current'], 0);
    });
  });

  test(
    'live server: host → code → attendee follows (app code, real API)',
    () async {
      // flutter_test blocks real HTTP (every call → 400) once widget tests
      // are in the file; this test needs the real server.
      final saved = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = saved);
      MeetingLive.api = ApiService.new;
      final host = Meeting(
        name: 'تجربة تلقائية',
        date: DateTime.now(),
        hymns: [3, 15, 1],
        place: 'القاعة',
      );
      await MeetingLive.publish(host);
      expect(host.code, hasLength(4));

      await phone('b');
      final guest = await MeetingLive.joinByCode(host.code!.toLowerCase());
      expect(guest.name, 'تجربة تلقائية');
      expect(guest.hymns, [3, 15, 1]);
      expect(guest.live, isTrue);

      await MeetingLive.setCurrent(host, 2);
      final f = MeetingFollower(guest)..start();
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(f.connected.value, isTrue);
      expect(f.current.value, 2);
      f.dispose();

      // Host edits the hymns → the server has the new list.
      await phone('a');
      host.hymns = [1, 3];
      await MeetingLive.publish(host);
      expect((await ApiService().meetingByCode(host.code!)).hymns, [1, 3]);
    },
    skip: Platform.environment['LIVE_API'] == null ? 'set LIVE_API=1' : false,
  );

  group('offline → online', () {
    test(
      'made offline, scanned, hymn moved — all show up once online',
      () async {
        final server = FakeMeetingServer();
        MeetingLive.api = () => ApiService(client: server.client);
        server.online = false;

        // Host makes the meeting with no internet; the QR has no code.
        final host = Meeting(
          name: 'اجتماع',
          date: DateTime.now(),
          hymns: [3, 15, 1],
        );
        await MeetingLive.publish(host);
        expect(host.code, isNull);
        final qr = MeetingShare.encode(host);
        expect(jsonDecode(qr)['i'], host.uid);

        // Attendee scans it (other phone) and opens it: waiting for the host.
        await phone('b');
        final guest = await MeetingsDb.saveJoined(MeetingShare.decode(qr)!);
        final f = MeetingFollower(guest);
        expect(f.active, isTrue);
        f.start();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(f.connected.value, isFalse);

        // Host moves to the 3rd hymn, still offline → kept pending.
        await phone('a');
        await MeetingLive.setCurrent(host, 2);
        expect((await MeetingsDb.pending()).single.id, host.id);

        // Internet is back: the retry sends everything.
        server.online = true;
        await MeetingLive.syncPending();
        final sent = (await MeetingsDb.get(host.id))!;
        expect(sent.code, isNotNull);
        expect(server.meetings[sent.code]!['current'], 2);
        expect(await MeetingsDb.pending(), isEmpty);

        // The attendee's next poll finds it by uid, learns the code, follows.
        await phone('b');
        await Future<void>.delayed(
          MeetingLive.pollEvery + const Duration(milliseconds: 300),
        );
        expect(f.connected.value, isTrue);
        expect(f.current.value, 2);
        expect(guest.code, sent.code);
        f.dispose();
      },
    );

    test('a retried create does not make a second meeting', () async {
      final server = FakeMeetingServer();
      final api = ApiService(client: server.client);
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [1]);
      final (c1, _, _) = await api.createMeeting(host);
      final (c2, t2, _) = await api.createMeeting(host);
      expect(c2, c1);
      expect(t2, host.hostToken);
      expect(server.meetings, hasLength(1));
    });

    test('still works with the first backend version (no uid)', () async {
      final server = FakeMeetingServer(v2: false);
      MeetingLive.api = () => ApiService(client: server.client);
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [1, 2, 3]);
      host.current = 1;
      await MeetingLive.publish(host);
      expect(host.code, isNotNull);
      expect(host.hostToken, 'secret'); // the server's own token
      expect(server.meetings[host.code]!['current'], 1); // sent after create
    });
  });

  test(
    'live server: made offline, scanned, then online → attendee follows',
    () async {
      final saved = HttpOverrides.current;
      HttpOverrides.global = null; // real network (see the test above)
      addTearDown(() => HttpOverrides.global = saved);

      // Host, no internet: meeting made, QR shown, moved to the 3rd hymn.
      MeetingLive.api = () => ApiService(
        client: MockClient((_) async => throw const SocketException('x')),
      );
      final host = Meeting(
        name: 'تجربة من غير نت',
        date: DateTime.now(),
        hymns: [3, 15, 1],
      );
      await MeetingLive.publish(host);
      await MeetingLive.setCurrent(host, 2);
      expect(host.code, isNull);
      final qr = MeetingShare.encode(host);

      // Attendee (other phone) scans; the server doesn't know it yet.
      MeetingLive.api = ApiService.new;
      await phone('b');
      final guest = await MeetingsDb.saveJoined(MeetingShare.decode(qr)!);
      final f = MeetingFollower(guest)..start();
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(f.connected.value, isFalse); // 404, quietly

      // Internet back on the host's phone.
      await phone('a');
      await MeetingLive.syncPending();
      final sent = (await MeetingsDb.get(host.id))!;
      expect(sent.code, hasLength(4));
      expect(await MeetingsDb.pending(), isEmpty);

      // Within a poll the attendee follows and learns the code.
      await phone('b');
      await Future<void>.delayed(
        MeetingLive.pollEvery + const Duration(seconds: 1),
      );
      expect(f.connected.value, isTrue);
      expect(f.current.value, 2);
      expect(guest.code, sent.code);

      // Host moves back to the 1st hymn → attendee follows.
      await phone('a');
      await MeetingLive.setCurrent(sent, 0);
      await phone('b');
      await Future<void>.delayed(
        MeetingLive.pollEvery + const Duration(seconds: 1),
      );
      expect(f.current.value, 0);
      f.dispose();

      // A repeated create (lost answer) gives the same meeting back.
      final (again, _, _) = await ApiService().createMeeting(sent);
      expect(again, sent.code);
    },
    timeout: const Timeout(Duration(seconds: 60)),
    skip: Platform.environment['LIVE_API'] == null ? 'set LIVE_API=1' : false,
  );

  group('backend update 2', () {
    late FakeMeetingServer server;
    setUp(() {
      server = FakeMeetingServer();
      MeetingLive.api = () => ApiService(client: server.client);
    });

    test('uid comes from the token (the backend\'s check vector)', () {
      expect(
        Meeting.uidForToken('0123456789abcdef0123456789abcdef'),
        'PrG9Q5lH63YpmOVmzMLgmc',
      );
      final m = Meeting(name: 'x', date: DateTime.now());
      expect(m.hostToken, hasLength(48));
      expect(m.uid, Meeting.uidForToken(m.hostToken!));
      expect(MeetingShare.encode(m), isNot(contains(m.hostToken!)));
      // A meeting saved by an older version with a random uid is fixed.
      final old = Meeting.fromJson({...m.toJson(), 'uid': 'random-old-uid'});
      expect(old.uid, m.uid);
    });

    test('422 (bad data) stops retrying instead of looping', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: []);
      await MeetingLive.publish(host);
      expect(host.code, isNull);
      expect(await MeetingsDb.pending(), isEmpty);
    });

    test('409 → new token + uid, then created', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [1]);
      final oldUid = host.uid;
      server.meetings['ZZZZ'] = {
        'code': 'ZZZZ',
        'uid': oldUid,
        'tok': 'someone-else',
        'hymns': [9],
        'current': 0,
      };
      await MeetingLive.publish(host);
      expect(host.code, isNotNull);
      expect(host.code, isNot('ZZZZ'));
      expect(host.uid, isNot(oldUid));
      expect(host.uid, Meeting.uidForToken(host.hostToken!));
    });

    test('create answered but the answer was lost → resend gets the '
        'same meeting, then the latest details', () async {
      final host = Meeting(name: 'أول اسم', date: DateTime.now(), hymns: [3]);
      await ApiService(client: server.client).createMeeting(host); // lost
      host
        ..createTried = true
        ..name = 'اسم جديد'
        ..hymns = [3, 15, 1]
        ..current = 2;
      await MeetingLive.publish(host);
      expect(server.meetings, hasLength(1));
      final s = server.meetings[host.code]!;
      expect(s['name'], 'اسم جديد');
      expect(s['hymns'], [3, 15, 1]);
      expect(s['current'], 2);
      expect(await MeetingsDb.pending(), isEmpty);
    });

    test('host moves to a hymn the server lacks → list sent first', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [3, 15]);
      await MeetingLive.publish(host);
      host.hymns = [3, 15, 880]; // edited, but the update didn't go out
      await MeetingLive.setCurrent(host, 2);
      expect(server.meetings[host.code]!['hymns'], [3, 15, 880]);
      expect(server.meetings[host.code]!['current'], 2);
    });

    test('attendee follows by hymn id when the host reordered', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [3, 15, 1]);
      await MeetingLive.publish(host);
      await phone('b');
      final guest = await MeetingsDb.saveJoined(
        MeetingShare.decode(MeetingShare.encode(host))!,
      );
      // Host reorders to [1, 3, 15] and sings 15 (now 3rd).
      await phone('a');
      host.hymns = [1, 3, 15];
      await MeetingLive.publish(host);
      await MeetingLive.setCurrent(host, 2);

      await phone('b');
      final f = MeetingFollower(guest)..start();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(guest.hymns, [3, 15, 1]); // my order: 15 is 2nd here
      expect(f.current.value, 1);
      f.dispose();
    });

    test('attendee fetches the list when the host added a hymn', () async {
      final host = Meeting(name: 'x', date: DateTime.now(), hymns: [3, 15]);
      await MeetingLive.publish(host);
      await phone('b');
      final guest = await MeetingsDb.saveJoined(
        MeetingShare.decode(MeetingShare.encode(host))!,
      );
      await phone('a');
      host.hymns = [3, 15, 880];
      await MeetingLive.publish(host);
      await MeetingLive.setCurrent(host, 2);

      await phone('b');
      final f = MeetingFollower(guest);
      var reloads = 0;
      f.hymnsChanged.addListener(() => reloads++);
      f.start();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(reloads, 1);
      expect(guest.hymns, [3, 15, 880]);
      expect(f.current.value, 2);
      expect((await MeetingsDb.get(guest.id))!.hymns, [3, 15, 880]);
      f.dispose();
    });
  });

  group('screens', () {
    late FakeMeetingServer server;
    setUp(() {
      server = FakeMeetingServer();
      MeetingLive.api = () => ApiService(client: server.client);
    });

    Widget app(String route, [Object? args]) => MaterialApp(
      key: UniqueKey(),
      onGenerateRoute: AppRouter.generateRoute,
      builder: (_, c) =>
          Directionality(textDirection: TextDirection.rtl, child: c!),
      onGenerateInitialRoutes: (_) => [
        AppRouter.generateRoute(RouteSettings(name: route, arguments: args)),
      ],
    );

    testWidgets('create: pick hymns → order → QR with the code', (t) async {
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);

      final d = MeetingDraft.instance..startNew();
      d.name = 'اجتماع الجمعة';
      await t.pumpWidget(app(Routes.hymnPicker));
      await _settle(t);
      await t.tap(find.text('أبانا الذي في السماء'));
      await t.tap(find.text('أبارك الرب'));
      await t.pump();
      expect(d.hymns.map((h) => h.id), [2, 1]);
      expect(find.text('اخترت ترنيمتين'), findsOneWidget);

      await t.tap(find.text('التالي: رتّب الترانيم'));
      await _settle(t);
      expect(find.text('ترانيم الاجتماع'), findsOneWidget);
      await t.tap(find.text('التالي: إنشاء QR'));
      await _settle(t, 10);

      expect(find.byType(QrImageView), findsOneWidget);
      final saved = (await t.runAsync(MeetingsDb.all))!.single;
      expect(saved.hymns, [2, 1]);
      expect(saved.code, isNotNull); // published in the background
      expect(find.text(saved.code!), findsOneWidget);
      expect(find.text('أبانا الذي في السماء'), findsWidgets);
      await t.pump(const Duration(seconds: 3));

      // Back from the QR → the meeting itself, not the creation screens.
      Navigator.of(t.element(find.byType(QrImageView))).pop();
      await _settle(t);
      await t.pump(const Duration(seconds: 1)); // page transition
      expect(find.text('ترتيب الترانيم'), findsOneWidget);
      expect(find.text('اجتماع الجمعة'), findsOneWidget);
      expect(find.text('ترانيم الاجتماع'), findsNothing);
      expect(find.text('اختار الترانيم'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('attendee follows the host', (t) async {
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);

      final host = Meeting(
        name: 'اجتماع الخدام',
        date: DateTime.now(),
        hymns: [3, 15, 1],
      );
      final guest = (await t.runAsync(() async {
        await MeetingLive.publish(host);
        await phone('b');
        return MeetingsDb.saveJoined(
          MeetingShare.decode(MeetingShare.encode(host))!,
        );
      }))!;

      await t.pumpWidget(app(Routes.meetingJoin, {'id': guest.id}));
      await _settle(t);
      expect(find.text('اجتماع الخدام'), findsOneWidget);
      expect(
        find.text('الاجتماع شغال دلوقتي · المنظّم بيحرّك الترانيم'),
        findsOneWidget,
      );
      expect(find.text('ترنيمة ١ من ٣'), findsOneWidget);

      // Host moves to the 3rd hymn; the next poll picks it up.
      server.meetings[host.code]!['current'] = 2; // the host's phone
      await t.pump(MeetingLive.pollEvery);
      await _settle(t);
      expect(find.text('ترنيمة ٣ من ٣'), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('hymn view shows the chorus and stanzas', (t) async {
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(Routes.hymnView, {'hymn': 3}));
      await _settle(t);
      expect(find.text('أبانا قد خارت'), findsOneWidget);
      expect(find.text('القرار'), findsWidgets);
      expect(find.text('المقطع الأول'), findsOneWidget);
      expect(find.text('ها أنا صانع أمراً جديداً الآن ينبت'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('حفظ'));
      await _settle(t);
      expect(await t.runAsync(MeetingsDb.favoriteHymns), [3]);
      await t.pump(const Duration(seconds: 3));
    });
  });
}
