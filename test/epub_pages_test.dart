import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/models/book.dart';
import 'package:quwwati/presentation/screens/library/book_reader_screen.dart';
import 'package:quwwati/presentation/screens/library/picture_book.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quwwati/data/services/epub_pages.dart';

/// A tiny EPUB: [pages] are the bodies of its spine pages, in order.
File _epub(Directory dir, List<String> pages) {
  final a = Archive();
  void add(String name, String text) {
    final bytes = utf8.encode(text);
    a.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('mimetype', 'application/epub+zip');
  add(
    'META-INF/container.xml',
    '<container><rootfiles><rootfile full-path="OEBPS/content.opf"/>'
        '</rootfiles></container>',
  );
  final items = StringBuffer(), spine = StringBuffer();
  for (var i = 0; i < pages.length; i++) {
    items.write('<item id="p$i" href="text/p$i.xhtml"/>');
    spine.write('<itemref idref="p$i"/>');
    add(
      'OEBPS/text/p$i.xhtml',
      '<html><head><title>صفحة</title></head><body>${pages[i]}</body></html>',
    );
    add('OEBPS/images/p$i.jpg', 'jpeg-$i');
  }
  add(
    'OEBPS/content.opf',
    '<package><manifest>$items</manifest><spine>$spine</spine></package>',
  );
  final f = File('${dir.path}/book.epub')
    ..writeAsBytesSync(ZipEncoder().encode(a));
  return f;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('epub_pages'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a book of page pictures → its pictures, in spine order', () {
    final f = _epub(dir, [
      '<section><img src="../images/p0.jpg" alt="صفحة 1"/></section>',
      '<div><img src="../images/p1.jpg"/></div>',
      '<svg><image xlink:href="../images/p2.jpg"/></svg>',
    ]);
    final out = EpubPages.pagesDir(f).path;
    final names = extractPages([f.path, out]);
    expect(names, ['p0001.jpg', 'p0002.jpg', 'p0003.jpg']);
    expect(File('$out/p0002.jpg').readAsStringSync(), 'jpeg-1');
  });

  test('a page with text → a text book (epub.js shows it)', () async {
    final f = _epub(dir, [
      '<img src="../images/p0.jpg"/>',
      '<p>في البدء كان الكلمة</p>',
    ]);
    expect(await EpubPages.of(f), isNull);
    // Remembered: the second open doesn't read the book again.
    f.deleteSync();
    expect(await EpubPages.of(f), isNull);
  });

  test('pictures are taken out once, then reused', () async {
    final f = _epub(dir, ['<img src="../images/p0.jpg"/>']);
    final first = await EpubPages.of(f);
    expect(first, hasLength(1));
    f.deleteSync(); // no need for the EPUB any more
    final again = await EpubPages.of(f);
    expect(again!.single.path, first!.single.path);
  });

  test('saved position → page', () {
    expect(EpubPages.pageOf(null), 0);
    expect(EpubPages.pageOf(EpubPages.position(7)), 7);
    // An older position saved by epub.js: spine item 5 (index 4).
    expect(EpubPages.pageOf('epubcfi(/6/10!/4/2/1:0)'), 4);
    expect(EpubPages.pageOf('garbage'), 0);
  });

  testWidgets('the reader opens a picture book natively at my page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'book_9_cfi': 'page:1'});
    final f = _epub(dir, [
      for (var i = 0; i < 4; i++) '<img src="../images/p$i.jpg"/>',
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BookReaderScreen(
            book: const Book(id: 9, title: 'كتاب', downloadUrl: ''),
            file: f,
          ),
        ),
      ),
    );
    // Taking the pictures out runs in an isolate (real time).
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 50 && find.byType(PictureBook).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pump();
    expect(find.byType(PictureBook), findsOneWidget);
    expect(find.byType(EpubViewer), findsNothing);
    expect(find.bySemanticsLabel('صفحة 2 من 4'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('الصفحة اللي بعدها'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('صفحة 3 من 4'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('book_9_cfi'), 'page:2');
    await tester.pumpWidget(const SizedBox()); // flushes the server save
  });
}
