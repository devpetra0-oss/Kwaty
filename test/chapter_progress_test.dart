import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/navigation/app_router.dart';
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
    await DailyStore.hasContent(); // open in the real zone
  });

  testWidgets('mark Matthew 5 as finished and save a verse', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.generateRoute,
        initialRoute: Routes.chapter,
        builder: (_, c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        onGenerateInitialRoutes: (_) => [
          AppRouter.generateRoute(
            const RouteSettings(
              name: Routes.chapter,
              arguments: {'bookId': 49, 'bookName': 'إنجيل متى', 'chapter': 5},
            ),
          ),
        ],
      ),
    );
    await _settle(t);

    // Real text, and opening the chapter saved the position.
    expect(find.textContaining('٤٨ آية'), findsOneWidget);
    final pos = await t.runAsync(ReadingDb.lastPosition);
    expect((pos!.book, pos.chapter), (49, 5));

    // Scroll to the end and press «خلصت الأصحاح».
    await t.scrollUntilVisible(
      find.text('خلصت الأصحاح'),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('خلصت الأصحاح'));
    await _settle(t);
    expect(await t.runAsync(() => ReadingDb.readChapters(49)), {5});
    expect(find.text('خلصت الأصحاح الخامس'), findsOneWidget);
    // "وقفت هنا" moved to the next chapter.
    final next = await t.runAsync(() => ReadingDb.positionIn(49));
    expect((next!.chapter, next.verse), (6, 1));

    // Save verse 3 from the toolbar.
    await t.scrollUntilVisible(
      find.textContaining('طُوبَى لِلْمَسَاكِينِ'),
      -600,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.textContaining('طُوبَى لِلْمَسَاكِينِ'));
    await t.pump();
    await t.tap(find.bySemanticsLabel('حفظ'));
    await _settle(t);
    final saved = await t.runAsync(ReadingDb.bookmarks);
    expect(saved!.single.verse, 3);
    expect(saved.single.text, contains('لِلْمَسَاكِينِ'));

    // Un-mark from the header check button.
    await t.tap(find.bySemanticsLabel('خلصت الأصحاح ده'));
    await _settle(t);
    expect(await t.runAsync(() => ReadingDb.readChapters(49)), isEmpty);
    await t.pump(const Duration(seconds: 3)); // let toasts finish
  });
}
