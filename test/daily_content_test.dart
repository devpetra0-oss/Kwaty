import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/presentation/screens/bible/verse_favorites.dart';
import 'package:quwwati/presentation/screens/daily/daily_puzzle_screen.dart';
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

void main() {
  setUpAll(() async {
    await _loadFonts();
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    ReadingDb.factoryOverride = databaseFactoryFfi;
    ReadingDb.pathOverride = inMemoryDatabasePath;
    DailyStore.factoryOverride = databaseFactoryFfi;
    DailyStore.pathOverride =
        '${Directory.systemTemp.createTempSync().path}/daily_remote.db';
    await DailyStore.hasContent(); // open in the real zone
  });

  test('24 November (Daily.xml v59)', () async {
    final c = (await DailyDb.forDate(DateTime(2026, 11, 24)))!;
    expect(c.question, 'كيف نتعامل مع التجارب');
    expect(c.answer, startsWith('المعروف هو أن التأديب'));
    expect(BibleDb.normalize(c.verse!), 'كونوا قديسين لاني انا قدوس');
    expect(c.verseRef, '1بط 1 : 16');
    expect(c.ndRef, 'عب 12 : 7');
    expect(c.father, 'نعم التجربة هى تلك التى تعلم الإنسان');
    expect(c.fatherBy, 'القديس الأنبا بيمن');
    expect(c.prayer, isNotEmpty);
    expect(c.thought, isNotEmpty);
    // Lines the source wrapped mid-sentence are joined.
    expect(DailyContent.paragraphs(c.meditation).length, 3);
  });

  test(
    'every day of the year has content; 29 Feb falls back to 28 Feb',
    () async {
      var d = DateTime(2028, 1, 1); // leap year
      while (d.year == 2028) {
        final c = await DailyDb.forDate(d, has: (c) => c.verse != null);
        expect(c, isNotNull, reason: '$d');
        d = DateTime(d.year, d.month, d.day + 1);
      }
      final feb29 = await DailyDb.forDate(DateTime(2028, 2, 29));
      expect((feb29!.date.month, feb29.date.day), (2, 28));
    },
  );

  test('a day without a question shows the closest earlier one', () async {
    var missing = 0;
    var d = DateTime(2026, 7, 1);
    while (d.month == 7) {
      final own = await DailyDb.forDate(d);
      if (own!.question == null) {
        missing++;
        final c = await DailyDb.forDate(d, has: (c) => c.question != null);
        expect(c!.question, isNotNull);
        expect(c.date.isBefore(d), isTrue);
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    expect(missing, greaterThan(0)); // July has 4 such days in v59
  });

  test('daily references are understood', () async {
    expect(prettyVerseRef('1بط 1 : 16'), 'بطرس الأولى ١ : ١٦');
    expect(prettyVerseRef('عب 12 : 7'), 'العبرانيين ١٢ : ٧');
    expect(prettyVerseRef('اف 5 : 10'), 'أفسس ٥ : ١٠');
    var ok = 0, all = 0;
    var d = DateTime(2026, 1, 1);
    while (d.year == 2026) {
      final c = (await DailyDb.forDate(d))!;
      for (final r in [c.verseRef, c.ndRef]) {
        if (r == null) continue;
        all++;
        if (parseVerseRef(r) != null) ok++;
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    // Deuterocanonical books (طو، حك…) have no text in the app.
    expect(ok / all, greaterThan(0.97), reason: '$ok / $all');
  });

  testWidgets('حاجة تحيّر shows today\'s question and answer', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final today = (await t.runAsync(
      () => DailyDb.forDate(DateTime.now(), has: (c) => c.question != null),
    ))!;

    await t.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: DailyPuzzleScreen(),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(t.takeException(), isNull);
    expect(find.text(today.question!), findsOneWidget);
    expect(
      find.text(DailyContent.paragraphs(today.answer).first),
      findsOneWidget,
    );

    // Previous day → another question.
    await t.ensureVisible(find.text('اليوم السابق'));
    await t.pump();
    await t.tap(find.text('اليوم السابق'));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(find.text(today.question!), findsNothing);
  });
}
