import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/takeaway_game.dart';
import 'package:quwwati/presentation/screens/verse/takeaway_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('words lose tashkeel and punctuation; short verses play whole', () {
    final r = TakeAwayRound.from(
      'مَا أَحْلَى مَسَاكِنَكَ يَا رَبَّ الْجُنُودِ',
      'مز 84 : 1',
      Random(1),
    )!;
    expect(r.answer, ['ما', 'أحلى', 'مساكنك', 'يا', 'رب', 'الجنود']);
    expect(r.ref, 'مز ٨٤ : ١');
    expect(r.shuffled, isNot(r.answer));
    expect(r.shuffled.toSet(), r.answer.toSet());
    final right = [for (final w in r.answer) r.shuffled.indexOf(w)];
    expect(r.isCorrect(right), isTrue);
    expect(r.isCorrect(right.reversed.toList()), isFalse);
  });

  test('long verses are cut at a clause, never mid-clause', () {
    const v =
        'لِيَتَحَنَّنِ اللهُ عَلَيْنَا وَلْيُبَارِكْنَا. لِيُنِرْ بِوَجْهِهِ عَلَيْنَا، '
        'لِكَيْ يُعْرَفَ فِي الأَرْضِ طَرِيقُكَ، وَفِي كُلِّ الأُمَمِ خَلاَصُكَ';
    expect(
      TakeAwayRound.playable(v),
      'لِيَتَحَنَّنِ اللهُ عَلَيْنَا وَلْيُبَارِكْنَا. لِيُنِرْ بِوَجْهِهِ عَلَيْنَا',
    );
    // First clause alone too long → skipped.
    expect(
      TakeAwayRound.playable(
        'وَاحِد اِثْنَان ثَلاَثَة أَرْبَعَة خَمْسَة سِتَّة سَبْعَة ثَمَانِيَة تِسْعَة عَشَرَة أَحَد',
      ),
      isNull,
    );
    expect(TakeAwayRound.playable('اللهُ مَحَبَّةٌ'), isNull); // too short
  });

  test('the deck starts with today, then no repeats', () async {
    TakeAwayDeck.versesOverride = () async => [
      for (var i = 0; i < 5; i++) ('كلمة$i أولى ثانية ثالثة', 'مز $i : 1'),
    ];
    final deck = TakeAwayDeck(
      random: Random(3),
      today: ('مَا أَحْلَى مَسَاكِنَكَ يَا رَبَّ', 'مز 84 : 1'),
    );
    await deck.load();
    expect(deck.next()!.ref, 'مز ٨٤ : ١');
    final refs = {for (var i = 0; i < 5; i++) deck.next()!.ref};
    expect(refs.length, 5);
    TakeAwayDeck.versesOverride = null;
  });

  test('most bundled daily verses can be played', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      '${Directory.current.path}/assets/db/content.db',
      options: OpenDatabaseOptions(readOnly: true),
    );
    final rows = await db.query('daily');
    await db.close();
    final verses = [
      for (final r in rows) ...[r['verse'], r['nd_verse']],
    ].whereType<String>().where((v) => v.trim().isNotEmpty).toSet();
    final ok = verses.where((v) => TakeAwayRound.playable(v) != null);
    // ignore: avoid_print
    print('playable ${ok.length} of ${verses.length}');
    expect(ok.length, greaterThan(400));
  });

  testWidgets('screen: plays a verse from the deck, then another', (t) async {
    TakeAwayDeck.versesOverride = () async => [
      ('طُوبَى لِلأُمَّةِ الَّتِي الرَّبُّ إِلهُهَا', 'مز 33 : 12'),
      ('مُخْتَبِرِينَ مَا هُوَ مَرْضِيٌّ عِنْدَ الرَّبِّ', 'اف 5 : 10'),
    ];
    addTearDown(() => TakeAwayDeck.versesOverride = null);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TakeAwayScreen(),
        ),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await t.pumpAndSettle();
    final first = find.textContaining(RegExp(r'(مز ٣٣|اف ٥)'));
    expect(first, findsOneWidget);
    final firstRef = (t.widget<Text>(first)).data;
    await t.tap(find.text('آية جديدة'));
    await t.pumpAndSettle();
    final second = (t.widget<Text>(
      find.textContaining(RegExp(r'(مز ٣٣|اف ٥)')),
    )).data;
    expect(second, isNot(firstRef));
  });
}
