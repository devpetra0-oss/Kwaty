import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/models/live_stream.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/presentation/screens/church/church_live_section.dart';

/// /live/current answers [body]; counts the calls.
ApiService _api(Object body, List<Uri> calls) => ApiService(
  client: MockClient((req) async {
    calls.add(req.url);
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }),
);

Widget _page(ApiService api) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [ChurchLiveSection(api: api)],
      ),
    ),
  ),
);

String _iso(Duration ago) =>
    DateTime.now().toUtc().subtract(ago).toIso8601String();

Map<String, Object?> _video(String id, String title, {Duration? ended}) => {
  'videoId': id,
  'title': title,
  'thumbnail': null, // no network in tests: the brown poster is shown
  'startedAt': _iso((ended ?? Duration.zero) + const Duration(hours: 2)),
  if (ended != null) 'endedAt': _iso(ended),
};

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Almarai');
    for (final w in ['Light', 'Regular', 'Bold', 'ExtraBold']) {
      final b = File('assets/fonts/Almarai-$w.ttf').readAsBytesSync();
      fonts.addFont(Future.value(ByteData.view(b.buffer)));
    }
    await fonts.load();
  });

  test('LiveStatus reads live + past (times in UTC)', () {
    final s = LiveStatus.fromJson({
      'live': null,
      'past': [
        {
          'videoId': 'a',
          'title': 'x',
          'startedAt': '2026-12-15T22:03:51Z',
          'endedAt': '2026-12-16T02:29:51Z',
        },
      ],
    });
    expect(s.live, isNull);
    expect(s.past.single.ended, isTrue);
    expect(s.past.single.endedAt, DateTime.utc(2026, 12, 16, 2, 29, 51));
    // An old server without `past` still works.
    expect(LiveStatus.fromJson({'live': null}).past, isEmpty);
  });

  testWidgets('a live: «مباشر دلوقتي», its real title, past lives below', (
    t,
  ) async {
    final calls = <Uri>[];
    await t.pumpWidget(
      _page(
        _api({
          'live': _video('liv1', 'التسبحة الكيهكية والقداس'),
          'past': [
            _video('old1', 'الإجتماع العام', ended: const Duration(days: 2)),
          ],
        }, calls),
      ),
    );
    await t.pumpAndSettle();

    expect(calls.single.path, endsWith('/api/v1/live/current'));
    expect(find.text('مباشر دلوقتي'), findsOneWidget);
    expect(find.text('التسبحة الكيهكية والقداس'), findsOneWidget);
    expect(find.text('شاهد دلوقتي'), findsOneWidget);
    expect(find.textContaining('بدأ من ساعتين'), findsOneWidget);
    // No fake schedule any more: past lives instead.
    expect(find.text('تسجيلات سابقة'), findsOneWidget);
    expect(find.text('الإجتماع العام'), findsOneWidget);
    expect(find.text('البث الجاي'), findsNothing);
  });

  testWidgets('no live: the last one, «بث مباشر سابق» with how long ago', (
    t,
  ) async {
    await t.pumpWidget(
      _page(
        _api({
          'live': null,
          'past': [
            _video('last', 'عشية الأحد', ended: const Duration(hours: 3)),
            _video('prev', 'قداس الجمعة', ended: const Duration(days: 3)),
          ],
        }, <Uri>[]),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('مباشر دلوقتي'), findsNothing);
    expect(find.text('آخر بث'), findsOneWidget);
    expect(find.text('عشية الأحد'), findsOneWidget);
    expect(find.text('بث مباشر سابق'), findsOneWidget); // the grey badge
    expect(find.text('بث مباشر سابق · خلص من ٣ ساعات'), findsOneWidget);
    expect(find.text('شاهد التسجيل'), findsOneWidget);
    expect(find.byType(ColorFiltered), findsNothing); // picture in colour
    expect(find.text('على يوتيوب'), findsNothing);
    // The big card's video is not repeated in the list.
    expect(find.text('قداس الجمعة'), findsOneWidget);
  });

  testWidgets('live with no past lives: «تسجيلات سابقة» still shown', (
    t,
  ) async {
    await t.pumpWidget(
      _page(_api({'live': _video('now', 'قداس الأحد'), 'past': []}, <Uri>[])),
    );
    await t.pumpAndSettle();

    expect(find.text('مباشر دلوقتي'), findsOneWidget);
    expect(find.text('تسجيلات سابقة'), findsOneWidget);
    expect(find.text('مفيش تسجيلات سابقة لسه'), findsOneWidget);
  });

  testWidgets('nothing at all: a calm message, no fake data', (t) async {
    await t.pumpWidget(_page(_api({'live': null, 'past': []}, <Uri>[])));
    await t.pumpAndSettle();

    expect(find.text('مفيش بث مباشر دلوقتي'), findsOneWidget);
    expect(find.text('تسجيلات سابقة'), findsNothing);
  });
}
