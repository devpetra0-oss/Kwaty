import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/presentation/screens/common/liturgy_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  const families = {
    'Almarai': ['Light', 'Regular', 'Bold', 'ExtraBold'],
    'Athanasius': ['Plain'],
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
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Kiahk المجمع renders Arabic + Coptic, language switch works', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final parts = (await t.runAsync(KiahkDb.parts))!;
    final majma = parts[1].$2.firstWhere((x) => x.name == 'المجمع');
    final sections = (await t.runAsync(
      () => KiahkDb.title(majma.id, majma.name),
    ))!;

    await t.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: LiturgyReaderScreen(
            title: majma.name,
            subtitle: 'تسبحة نصف الليل',
            load: () async => sections,
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));

    expect(t.takeException(), isNull);
    expect(find.textContaining('اشفعى فينا'), findsWidgets);
    expect(find.textContaining('Ari`precbeuin'), findsWidgets);

    await t.tap(find.text('عربي'));
    await t.pump();
    expect(find.textContaining('Ari`precbeuin'), findsNothing);
    expect(find.textContaining('اشفعى فينا'), findsWidgets);
  });
}
