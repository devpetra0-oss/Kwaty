import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:quwwati/presentation/screens/bible/verse_favorites.dart';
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

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    ReadingDb.factoryOverride = databaseFactoryFfi;
    ReadingDb.pathOverride = inMemoryDatabasePath;
    DailyStore.factoryOverride = databaseFactoryFfi;
    DailyStore.pathOverride =
        '${Directory.systemTemp.createTempSync().path}/daily_remote.db';
    // Open the DBs in the real zone; the widget test runs in a fake one.
    await DailyDb.forDate(DateTime.now());
  });

  test('verse references are understood', () {
    expect(parseVerseRef('١ بطرس ٥ : ١٠'), (69, 5, 10));
    expect(parseVerseRef('يوحنا 3:16'), (52, 3, 16));
    expect(parseVerseRef('مزمور ٢٣ : ١'), (19, 23, 1));
    expect(parseVerseRef('فيلبي ٤ : ١٣'), (59, 4, 13));
    expect(parseVerseRef('كلام بس'), isNull);
  });

  testWidgets('heart on آية اليوم → shows in آياتي المحفوظة', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    Widget app(String route) => MaterialApp(
      key: ValueKey(route),
      onGenerateRoute: AppRouter.generateRoute,
      builder: (_, c) =>
          Directionality(textDirection: TextDirection.rtl, child: c!),
      onGenerateInitialRoutes: (_) => [
        AppRouter.generateRoute(RouteSettings(name: route)),
      ],
    );

    await t.pumpWidget(app(Routes.verse));
    await _settle(t);
    await t.tap(find.bySemanticsLabel('إضافة للمفضلة'));
    await _settle(t);

    // Today's verse comes from Daily.xml, so read what to expect.
    final today = (await t.runAsync(
      () => DailyDb.forDate(DateTime.now(), has: (c) => c.verse != null),
    ))!;
    final ref = parseVerseRef(today.verseRef!)!;
    final bibleText = (await t.runAsync(
      () => BibleDb.verse(ref.$1, ref.$2, ref.$3),
    ))!.text;

    final saved = (await t.runAsync(ReadingDb.bookmarks))!;
    expect(saved.single.book, ref.$1);
    expect((saved.single.chapter, saved.single.verse), (ref.$2, ref.$3));
    // The Bible's own text (with diacritics) is stored.
    expect(saved.single.text, bibleText);

    await t.pumpWidget(app(Routes.favorites));
    await _settle(t);
    expect(find.text('آية واحدة'), findsOneWidget);
    expect(find.text(bibleText), findsOneWidget);
    expect(find.text(prettyVerseRef(today.verseRef!)), findsOneWidget);
    await t.pump(const Duration(seconds: 3)); // toasts

    // Note on the saved verse: saving must not throw while the sheet closes
    // (the text controller used to be disposed mid-animation).
    await t.tap(find.bySemanticsLabel('أضف ملاحظة'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'افتكرها وقت القلق');
    await t.tap(find.text('حفظ الملاحظة'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 30)); // close animation
    }
    expect(t.takeException(), isNull);
    await _settle(t);
    expect(
      (await t.runAsync(ReadingDb.bookmarks))!.single.note,
      'افتكرها وقت القلق',
    );
    expect(find.text('افتكرها وقت القلق'), findsOneWidget);
  });
}
