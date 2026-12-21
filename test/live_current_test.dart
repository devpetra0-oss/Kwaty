import 'dart:convert';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/data/services/push_service.dart';
import 'package:quwwati/presentation/screens/live/live_player_screen.dart';

/// An ApiService whose /live/current answers [status] with [body].
ApiService _api(int status, Object body, {List<Uri>? calls}) => ApiService(
  client: MockClient((req) async {
    calls?.add(req.url);
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }),
);

Widget _screen(ApiService api) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: LivePlayerScreen(api: api),
  ),
);

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Almarai');
    for (final w in ['Light', 'Regular', 'Bold', 'ExtraBold']) {
      final b = File('assets/fonts/Almarai-$w.ttf').readAsBytesSync();
      fonts.addFont(Future.value(ByteData.view(b.buffer)));
    }
    await fonts.load();
  });

  group('GET /live/current', () {
    test('a live → LiveInfo', () async {
      final calls = <Uri>[];
      final live = await _api(200, {
        'live': {
          'videoId': 'abc123',
          'title': 'القداس الإلهي',
          'thumbnail': 'https://i.ytimg.com/vi/abc123/hqdefault.jpg',
        },
      }, calls: calls).liveCurrent();
      expect(calls.single.path, endsWith('/api/v1/live/current'));
      expect(live!.videoId, 'abc123');
      expect(live.title, 'القداس الإلهي');
      expect(live.thumbnail, isNotNull);
      expect(live.url, 'https://www.youtube.com/watch?v=abc123');
    });

    test('no live → null (thumbnail may be null too)', () async {
      expect(await _api(200, {'live': null}).liveCurrent(), isNull);
      final l = await _api(200, {
        'live': {'videoId': 'x1', 'title': 't', 'thumbnail': null},
      }).liveCurrent();
      expect(l!.thumbnail, isNull);
    });
  });

  test('only «live» messages open the live screen', () {
    expect(
      PushService.liveVideoOf(
        const RemoteMessage(data: {'type': 'live', 'videoId': 'abc123'}),
      ),
      'abc123',
    );
    expect(
      PushService.liveVideoOf(
        const RemoteMessage(data: {'type': 'answer', 'videoId': 'abc123'}),
      ),
      isNull,
    );
    expect(
      PushService.liveVideoOf(const RemoteMessage(data: {'type': 'live'})),
      isNull,
    );
  });

  testWidgets('no live → empty state with past streams', (tester) async {
    await tester.pumpWidget(_screen(_api(200, {'live': null})));
    await tester.pump(); // the answer
    await tester.pump();
    expect(find.text('لا يوجد بث مباشر الآن'), findsOneWidget);
    expect(find.text('هيوصلك إشعار أول ما البث يبدأ'), findsOneWidget);
    expect(find.text('البثوث السابقة'), findsOneWidget);
  });

  testWidgets('server error → message + retry', (tester) async {
    var calls = 0;
    final api = ApiService(
      client: MockClient((_) async {
        calls++;
        return calls == 1
            ? http.Response('', 500)
            : http.Response.bytes(utf8.encode('{"live":null}'), 200);
      }),
    );
    await tester.pumpWidget(_screen(api));
    await tester.pump();
    await tester.pump();
    expect(find.text('حاول تاني'), findsOneWidget);

    await tester.tap(find.text('حاول تاني'));
    await tester.pump();
    await tester.pump();
    expect(find.text('لا يوجد بث مباشر الآن'), findsOneWidget);
    expect(calls, 2);
  });
}
