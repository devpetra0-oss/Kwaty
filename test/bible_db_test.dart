import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/presentation/screens/bible/bible_books_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // assets/holy (طوبيا)
  setUpAll(() {
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
  });

  test('Genesis 1:1 with its heading', () async {
    final v = await BibleDb.verse(1, 1, 1);
    expect(v!.heading, 'البدء');
    expect(v.text, startsWith('فِي الْبَدْءِ خَلَقَ اللهُ'));
  });

  test('Matthew 5 (app id 49) has 48 verses', () async {
    final ch = await BibleDb.chapter(49, 5);
    expect(ch.length, 48);
    expect(ch.first.heading, contains('الموعظة على الجبل'));
  });

  test('every chapter in the book list has text', () async {
    for (final g in [...otGroups, ...ntGroups]) {
      for (final b in g.books) {
        if (!BibleDb.hasText(b.id)) continue;
        for (final c in b.chapterList) {
          expect(
            (await BibleDb.chapter(b.id, c)),
            isNotEmpty,
            reason: '${b.name} $c',
          );
        }
      }
    }
  });

  test('deuterocanonical books come from bible.db', () async {
    expect(await BibleDb.chapter(40, 1), isNotEmpty); // طوبيا
    expect(await BibleDb.chapter(41, 1), isNotEmpty); // يهوديت
    expect(await BibleDb.chapter(42, 10), isNotEmpty); // تتمة أستير ص ١٠
    expect(await BibleDb.chapter(46, 13), isNotEmpty); // تتمة دانيال ص ١٣
    expect(await BibleDb.chapter(42, 1), isEmpty); // starts at ١٠
  });

  test('search ignores diacritics and letter forms', () async {
    final r = await BibleDb.search('الرب راعي فلا يعوزني');
    expect(
      r.map((v) => '${v.book}:${v.chapter}:${v.verse}'),
      contains('19:23:1'),
    );
    expect(await BibleDb.search('   '), isEmpty);
  });
  test("finds books from typed names", () {
    expect(findBibleBook("يوحنا")?.id, 52);
    expect(findBibleBook("إنجيل متى")?.id, 49);
    expect(findBibleBook("١ كورنثوس")?.id, 55);
    expect(findBibleBook("1 يوحنا")?.id, 71);
    expect(findBibleBook("صموئيل الثاني")?.id, 10);
    expect(findBibleBook("مزامير")?.id, 19);
    expect(findBibleBook("طوبيا")?.id, 40);
    expect(findBibleBook("يهوديت")?.id, 41);
    expect(findBibleBook("مزمور")?.id, 19);
    expect(findBibleBook("متي")?.id, 49);
    expect(findBibleBook("رؤيا يوحنا")?.id, 75);
    expect(findBibleBook("أعمال")?.id, 53);
  });
}
