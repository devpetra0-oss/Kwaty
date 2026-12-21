import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/data/services/bundled_book.dart';
import 'package:quwwati/data/services/takla_commentary.dart';
import 'package:quwwati/presentation/screens/commentary/commentary_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'طوبيا: full text from assets/holy, section titles as headings',
    () async {
      expect(BibleDb.hasText(40), isTrue);
      expect(BibleDb.hasText(41), isFalse); // يهوديت: not bundled yet

      var total = 0;
      for (var c = 1; c <= 14; c++) {
        final verses = await BibleDb.chapter(40, c);
        expect(verses, isNotEmpty, reason: 'chapter $c');
        // 1..n with no gaps
        expect(
          [for (final v in verses) v.verse],
          [for (var i = 1; i <= verses.length; i++) i],
        );
        total += verses.length;
      }
      expect(total, 297);

      final ch1 = await BibleDb.chapter(40, 1);
      expect(ch1.first.heading, 'سبى طوبيا');
      expect(ch1.first.text, startsWith('كان طوبيا'));
      expect((await BibleDb.verse(40, 1, 2))!.text, startsWith('قد جلى'));
    },
  );

  test('طوبيا: every verse has its commentary', () async {
    final b = await BundledBook.load(40);
    expect(b.author, contains('مارمرقس'));
    for (var c = 1; c <= 14; c++) {
      for (final v in b.chapter(c)) {
        final r = b.commentary(c, v.verse);
        expect(r, isNotNull, reason: '$c:${v.verse}');
        expect(r!.from, lessThanOrEqualTo(v.verse));
        expect(
          r.paragraphs.where((p) => p.kind == TaklaParagraphKind.body),
          isNotEmpty,
        );
      }
    }
    final r = b.commentary(1, 1)!;
    expect(r.paragraphs.first.kind, TaklaParagraphKind.heading);
    expect(r.paragraphs.first.text, 'سبى طوبيا');
    expect(r.paragraphs[1].text, 'جلى : سبى.');
  });

  testWidgets('commentary sheet for طوبيا reads the bundled commentary', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // Never touch st-takla.org for this book.
    TaklaCommentaryService.pageOverride = (_) async =>
        throw StateError('st-takla must not be used for طوبيا');
    addTearDown(() => TaklaCommentaryService.pageOverride = null);

    await t.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: CommentaryPanel(
              bookId: 40,
              chapter: 1,
              verse: 1,
              verseText: 'كان طوبيا…',
              reference: 'طوبيا ١ : ١',
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await t.runAsync(() => BundledBook.load(40));
    await t.pump();
    await t.pump();
    expect(find.text('سبى طوبيا'), findsOneWidget);
    expect(find.text('جلى : سبى.'), findsOneWidget);
    await t.scrollUntilVisible(
      find.textContaining('مصدر التفسير'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('مصدر التفسير: تفسير سفر طوبيا'),
      findsOneWidget,
    );
    expect(find.textContaining('الأنبا تكلا'), findsNothing);
  });
}
