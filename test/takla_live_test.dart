// Checks verse extraction against the live st-takla.org pages.
// Run: flutter test test/takla_live_test.dart --dart-define=LIVE_TAKLA=true
@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quwwati/data/services/takla_commentary.dart';

const _live = bool.fromEnvironment('LIVE_TAKLA');

void main() {
  const cases = [
    (1, 1, 1),
    (2, 38, 3),
    (19, 23, 1),
    (19, 119, 105),
    (19, 151, 1),
    (20, 3, 5),
    (23, 53, 5),
    (27, 3, 17),
    (39, 4, 2),
    (49, 5, 6),
    (52, 1, 1),
    (54, 8, 28),
    (55, 13, 4),
    (67, 11, 1),
    (75, 22, 20),
  ];
  for (final (book, chapter, verse) in cases) {
    for (final a in TaklaAuthor.values) {
      test('${a.name} $book:$chapter:$verse', () async {
        if (!TaklaCommentaryService.has(a, book, chapter)) {
          // ignore: avoid_print
          print('-- ${a.name} has no $book:$chapter');
          return;
        }
        final url = TaklaCommentaryService.chapterUrl(a, book, chapter, verse)!;
        final res = await http.get(url, headers: {'User-Agent': 'Mozilla/5.0'});
        expect(res.statusCode, 200, reason: '$url');
        final html = TaklaCommentaryService.decodePage(
          res.bodyBytes,
          res.headers['content-type'],
        );
        final r = TaklaCommentaryService.extract(html, verse);
        final words =
            r?.$2.fold<int>(0, (n, p) => n + p.text.split(' ').length) ?? 0;
        final first = r?.$2.first.text ?? '';
        // ignore: avoid_print
        print(
          '${a.name} $book:$chapter:$verse → from ${r?.$1} · ${r?.$2.length} ¶ · $words words · ${first.length > 70 ? first.substring(0, 70) : first}',
        );
        expect(r, isNotNull, reason: '$url');
        expect(r!.$1, lessThanOrEqualTo(verse));
        expect(words, greaterThan(15));
        expect(words, lessThan(8000));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }, skip: !_live);
    }
  }
}
