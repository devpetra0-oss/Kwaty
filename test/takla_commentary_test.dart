import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/takla_commentary.dart';

String _page(String name) => TaklaCommentaryService.decodePage(
  File('test/fixtures/takla/$name.html').readAsBytesSync(),
);

String _all((int, List<TaklaParagraph>)? r) =>
    r!.$2.map((p) => p.text).join('\n');

void main() {
  final malaty = _page('malaty_john_03');
  final fekry = _page('fekry_john_03');

  test('windows-1256 pages decode to Arabic', () {
    expect(malaty, contains('تفسير إنجيل يوحنا'));
    expect(
      TaklaCommentaryService.decodeEntities('&quot;أ&quot; &#1649; &nbsp;x'),
      '"أ" ٱ  x',
    );
  });

  test('Malaty John 3:16 — the verse, commentary and the saint quoted', () {
    final r = TaklaCommentaryService.extract(malaty, 16);
    expect(r!.$1, 16);
    expect(r.$2.first.kind, TaklaParagraphKind.verse);
    expect(r.$2.first.text, contains('هكذا أحب'));
    expect(
      r.$2.any(
        (p) =>
            p.kind == TaklaParagraphKind.attribution &&
            p.text.contains('الذهبي'),
      ),
      isTrue,
    );
    // Stops before verse 17.
    expect(_all(r), isNot(contains('[17]')));
  });

  test('Malaty: anchor inside a section heading (verse 18)', () {
    final r = TaklaCommentaryService.extract(malaty, 18);
    expect(r!.$1, 18);
    expect(r.$2.first.text, startsWith('18'));
  });

  test('Fekry: a section explaining verses 14–15 together', () {
    final a = TaklaCommentaryService.extract(fekry, 14)!;
    final b = TaklaCommentaryService.extract(fekry, 15)!;
    expect(a.$2.first.text, startsWith('الآيات (14-15)'));
    expect(_all(b), _all(a));
  });

  test('last verse stops before the page footer', () {
    final r = TaklaCommentaryService.extract(fekry, 36);
    expect(_all(r), contains('طريق الحياة الأبدية'));
    expect(_all(r), isNot(contains('تفاسير أصحاحات')));
    expect(_all(r), isNot(contains('الكتاب المقدس المسموع')));
  });

  test('chapter URLs, Psalm 119 parts and missing chapters', () {
    expect(
      TaklaCommentaryService.chapterUrl(
        TaklaAuthor.malaty,
        52,
        3,
        16,
      ).toString(),
      'https://st-takla.org/pub_Bible-Interpretations/Holy-Bible-Tafsir-02-New-Testament/'
      'Father-Tadros-Yacoub-Malaty/04-Enjeel-Youhanna/Tafseer-Engeel-Yohanna__01-Chapter-03.html',
    );
    expect(
      TaklaCommentaryService.chapterUrl(
        TaklaAuthor.fekry,
        19,
        23,
        1,
      ).toString(),
      endsWith('Tafseer-Sefr-El-Mazamir__01-Chapter-023.html'),
    );
    expect(
      TaklaCommentaryService.chapterUrl(
        TaklaAuthor.malaty,
        19,
        119,
        105,
      ).toString(),
      endsWith('__01-Chapter-119-14.html'),
    );
    // Malaty's Exodus stops at 35 → only Fekry for Exodus 38.
    expect(TaklaCommentaryService.authorsFor(2, 38), [TaklaAuthor.fekry]);
    expect(TaklaCommentaryService.authorsFor(52, 3), TaklaAuthor.values);
    expect(
      TaklaCommentaryService.authorsFor(40, 1),
      isEmpty,
    ); // deuterocanon id
  });
}
