import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/bible_api.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/data/services/verse_words.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:quwwati/presentation/design/q_kit.dart';
import 'package:quwwati/presentation/screens/bible/bible_books_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Lets real (ffi) database work finish between frames.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('Almarai');
    for (final w in ['Light', 'Regular', 'Bold', 'ExtraBold']) {
      final b = File('assets/fonts/Almarai-$w.ttf').readAsBytesSync();
      fonts.addFont(Future.value(ByteData.view(b.buffer)));
    }
    await fonts.load();
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    ReadingDb.factoryOverride = databaseFactoryFfi;
    ReadingDb.pathOverride = inMemoryDatabasePath;
    DailyStore.factoryOverride = databaseFactoryFfi;
    DailyStore.pathOverride =
        '${Directory.systemTemp.createTempSync().path}/daily_remote.db';
    await DailyStore.hasContent();
  });
  tearDown(() {
    BibleApi.clientOverride = null;
    BibleApi.clear();
  });

  test('the file\'s 66 books map to our book ids', () {
    final raw = File(VerseWords.asset).readAsStringSync();
    final books = (jsonDecode(raw) as Map)['books'] as List;
    expect(books.length, 66);
    for (var i = 0; i < books.length; i++) {
      final id = VerseWords.appBookId(i);
      expect(BibleDb.hasText(id), isTrue, reason: '${books[i]['book']}');
      expect(
        bibleBookById(id)!.name,
        contains((books[i]['book'] as String).split(' ').last),
        reason: '${books[i]['book']} → $id',
      );
    }
  });

  test('عوبديا ١: the words are found in the verses', () async {
    final words = await VerseWords.chapter(31, 1);
    expect(words, contains('أَدُومَ'));
    final v1 = (await BibleDb.verse(31, 1, 1))!;
    expect(
      [for (final s in VerseWords.find(v1.text, words)) s.word],
      ['أَدُومَ', 'رَسُولٌ'],
    );
    final v18 = (await BibleDb.verse(31, 1, 18))!;
    expect(
      VerseWords.find(v18.text, words).where((s) => s.word == 'عِيسُو').length,
      2, // every time it appears
    );
    expect(await VerseWords.chapter(40, 1), isEmpty); // طوبيا: not in file
  });

  test('find: whole words only, the longer phrase wins', () {
    const text = 'فَإِنَّهُ قَرِيبٌ يَوْمُ الرَّبِّ وَالرَّبِّيُّ الرَّبِّ.';
    final s = VerseWords.find(text, ['الرَّبِّ', 'يَوْمُ الرَّبِّ']);
    expect([for (final x in s) x.word], ['يَوْمُ الرَّبِّ', 'الرَّبِّ']);
    for (final x in s) {
      expect(text.substring(x.start, x.end), x.word);
    }
    // not inside «وَالرَّبِّيُّ»
    expect(s.last.start, text.lastIndexOf('الرَّبِّ'));
  });

  http.Response json(Object o, [int code = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), code);

  /// The API: عوبديا 1:19 has جِلْعَادَ with its definition and
  /// أَفْرَايِمَ with only its term_key (→ the dictionary endpoint).
  MockClient api(List<Uri> calls) => MockClient((r) async {
    calls.add(r.url);
    if (r.url.path.endsWith('/bible/verses/obadiah-001-019')) {
      return json({
        'data': {
          'id': 'obadiah-001-019',
          'words': [
            {
              'word': 'جِلْعَادَ',
              'start_pos': 120,
              'end_pos': 128,
              'term_key': 'k/gilead',
              'definition': 'اسم عبري معناه (صلب أو خشن).\nسطر تاني',
              'source': 'قاموس الكتاب المقدس',
            },
            {'word': 'أَفْرَايِمَ', 'term_key': 'k/ephraim'},
          ],
        },
      });
    }
    if (r.url.path.endsWith('/bible/verses/obadiah-001-001')) {
      return json({
        'data': {
          'words': [
            {'word': 'أَدُومَ', 'definition': 'معنى الاسم (أحمر).'},
          ],
        },
      });
    }
    if (r.url.path.endsWith('/bible/dictionary') &&
        r.url.queryParameters['key'] == 'k/ephraim') {
      return json({
        'data': {'word': 'أفرايم', 'definition': 'كلمة عبرية معناها الأثمار'},
      });
    }
    return json({'message': 'الآية غير موجودة.'}, 404);
  });

  test('meaning: from the verse endpoint, then the dictionary', () async {
    final calls = <Uri>[];
    BibleApi.clientOverride = api(calls);
    expect(VerseWords.verseId('genesis', 1, 2), 'genesis-001-002');

    final m = await VerseWords.meaning(31, 1, 19, 'جِلْعَادَ');
    expect(m.definition, startsWith('اسم عبري'));
    expect(m.source, 'قاموس الكتاب المقدس');
    expect(calls.single.path, endsWith('/bible/verses/obadiah-001-019'));

    // Same verse: no second request; a word with only term_key → dictionary.
    final e = await VerseWords.meaning(31, 1, 19, 'أَفْرَايِمَ');
    expect(e.definition, 'كلمة عبرية معناها الأثمار');
    expect(calls.length, 2);
    expect(calls.last.queryParameters['key'], 'k/ephraim');

    // Tashkeel differs a little → still the same word.
    expect(
      (await VerseWords.meaning(31, 1, 19, 'جلعاد')).definition,
      startsWith('اسم عبري'),
    );

    await expectLater(
      VerseWords.meaning(31, 1, 19, 'كلمة'),
      throwsA(isA<WordMeaningMissing>()),
    );
    await expectLater(
      VerseWords.meaning(31, 1, 5, 'لَيْل'), // 404 from the server
      throwsA(isA<WordMeaningMissing>()),
    );
  });

  testWidgets('tap a coloured word → its meaning from the API', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    BibleApi.clientOverride = api([]);
    await t.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.generateRoute,
        builder: (_, c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        onGenerateInitialRoutes: (_) => [
          AppRouter.generateRoute(
            const RouteSettings(
              name: Routes.chapter,
              arguments: {'bookId': 31, 'bookName': 'عوبديا', 'chapter': 1},
            ),
          ),
        ],
      ),
    );
    await _settle(t);

    TextSpan? word;
    for (final r in t.widgetList<RichText>(find.byType(RichText))) {
      r.text.visitChildren((s) {
        if (s is TextSpan && s.text == 'أَدُومَ' && s.recognizer != null) {
          word ??= s;
        }
        return true;
      });
    }
    expect(word, isNotNull, reason: 'أدوم is a tappable span');
    expect(word!.style!.color, QC.green);

    (word!.recognizer! as TapGestureRecognizer).onTap!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('معنى الكلمة'), findsOneWidget);
    expect(find.text('عوبديا ١ : ١'), findsOneWidget);
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pumpAndSettle();
    expect(find.text('معنى الاسم (أحمر).'), findsOneWidget);
    expect(find.textContaining('المصدر'), findsNothing); // none sent
  });
}
