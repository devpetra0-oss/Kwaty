import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/services/bible_api.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/bible_db.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/data/services/takla_commentary.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:quwwati/presentation/screens/commentary/commentary_screen.dart';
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

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 60));
  }
}

Finder _selectable(String part) => find.byWidgetPredicate(
  (w) => w is SelectableText && (w.data ?? '').contains(part),
);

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
    // Our API: only التكوين is on the server (like now); any other book
    // → 404 → st-takla.org.
    BibleApi.clientOverride = MockClient((r) async {
      final p = r.url.path;
      Object? body;
      if (p.endsWith('/bible/verses/genesis-001-002')) body = _gen1v2;
      if (p.endsWith('/bible/books/genesis')) {
        body = {
          'data': {
            'book_key': 'genesis',
            'commentary': {
              'title': 'تفسير سفر التكوين',
              'author': 'كهنة وخدام كنيسة مار مرقس بمصر الجديدة',
              'source': 'https://coptic-treasures.com/',
            },
          },
        };
      }
      return body == null
          ? http.Response.bytes(
              utf8.encode('{"message":"الآية غير موجودة."}'),
              404,
            )
          : http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final pages = {
      'Father-Tadros-Yacoub-Malaty': 'malaty_john_03',
      'Father-Antonious-Fekry': 'fekry_john_03',
    };
    TaklaCommentaryService.pageOverride = (url) async {
      final key = pages.keys.firstWhere((k) => url.path.contains(k));
      return TaklaCommentaryService.decodePage(
        File('test/fixtures/takla/${pages[key]}.html').readAsBytesSync(),
      );
    };
  });

  testWidgets('تفسير opens as a sheet over the chapter (John 3:16)', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.generateRoute,
        builder: (_, c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        onGenerateInitialRoutes: (_) => [
          AppRouter.generateRoute(
            const RouteSettings(
              name: Routes.chapter,
              arguments: {
                'bookId': 52,
                'bookName': 'إنجيل يوحنا',
                'chapter': 3,
              },
            ),
          ),
        ],
      ),
    );
    await _settle(t);

    final v16 = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          BibleDb.normalize(
            w.data ?? w.textSpan?.toPlainText() ?? '',
          ).contains('حتي بذل ابنه الوحيد'), // Text.rich: coloured words
    );
    await t.ensureVisible(v16);
    await t.pump();
    await t.tap(v16);
    await t.pump();
    await t.tap(find.text('تفسير'));
    await _settle(t);

    expect(t.takeException(), isNull);
    // Sheet over the chapter: both are on screen.
    expect(find.text('تفسير الآية'), findsOneWidget);
    expect(find.text('إنجيل يوحنا'), findsOneWidget);
    expect(find.text('يوحنا ٣ : ١٦'), findsWidgets);
    expect(_selectable('هكذا أحب'), findsWidgets);
    if (const bool.fromEnvironment('SHOT')) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/commentary_sheet.png'),
      );
    }

    // Switch commentator, then close.
    await t.tap(find.text('تفسير فكري'));
    await _settle(t);
    expect(_selectable('آية (16)'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('إغلاق'));
    await t.pumpAndSettle();
    expect(find.text('تفسير الآية'), findsNothing);
  });

  testWidgets('تفسير from our API: section, commentary, تأمل, source', (
    t,
  ) async {
    // Never st-takla.org for a book on our server.
    final saved = TaklaCommentaryService.pageOverride;
    TaklaCommentaryService.pageOverride = (_) async =>
        throw StateError('st-takla must not be used for التكوين');
    addTearDown(() => TaklaCommentaryService.pageOverride = saved);

    await t.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: CommentaryPanel(
              bookId: 1,
              chapter: 1,
              verse: 2,
              verseText: 'وَكَانَتِ الأَرْضُ خَرِبَةً وَخَالِيَةً…',
              reference: 'التكوين ١ : ٢',
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await _settle(t);

    expect(find.text('اليوم الأول (خلقة النور)'), findsOneWidget);
    expect(_selectable('خربة وخالية: بالعبرية'), findsOneWidget);
    expect(_selectable('سطر تاني من التفسير'), findsOneWidget);
    expect(find.text('تفسير صفحة'), findsNothing); // no ملطي/فكري switch
    expect(find.textContaining('الأنبا تكلا'), findsNothing);
    await t.scrollUntilVisible(
      find.textContaining('مصدر التفسير'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('تأمل'), findsOneWidget);
    expect(_selectable('روح الله الساكن فيك'), findsOneWidget);
    expect(
      find.text(
        'مصدر التفسير: تفسير سفر التكوين · كهنة وخدام كنيسة مار مرقس بمصر الجديدة',
      ),
      findsOneWidget,
    );
  });
}

/// `GET /bible/verses/genesis-001-002`, trimmed (same shape as the server).
const _gen1v2 = {
  'data': {
    'id': 'genesis-001-002',
    'book_key': 'genesis',
    'chapter': 1,
    'number': 2,
    'text': 'وَكَانَتِ الأَرْضُ خَرِبَةً وَخَالِيَةً…',
    'missing': false,
    'words': [
      {
        'word': 'الْغَمْرِ',
        'start_pos': 56,
        'end_pos': 65,
        'term_key': 'k/gh-043',
        'definition': 'غمر | الغمر',
      },
    ],
    'commentary': [
      {
        'id': 'genesis-001-c002',
        'verses_label': '2',
        'from_verse': 2,
        'to_verse': 2,
        'text': 'خربة وخالية: بالعبرية قفر وتشويش.\nسطر تاني من التفسير',
      },
    ],
    'section': {
      'id': 'genesis-001-s01',
      'number': '1',
      'title': 'اليوم الأول (خلقة النور)',
      'from_verse': 1,
      'to_verse': 5,
      'meditation': 'مهما كنت مشوش، روح الله الساكن فيك قادر أن يخلق حياة.',
    },
    'cross_references': [],
  },
};
