import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/data/services/reading_schedule.dart';
import 'package:quwwati/data/services/reading_schedule_reminder.dart';
import 'package:quwwati/presentation/screens/reading_schedule/reading_schedule_screen.dart';
import 'package:quwwati/presentation/screens/reading_schedule/schedule_builder_screen.dart';
import 'package:quwwati/presentation/screens/daily/daily_common.dart'
    show arabicDate;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DateTime _d(int y, int m, int d) => DateTime(y, m, d);

ReadingSchedule _mark(int days, {DateTime? start}) => ReadingSchedule(
  books: const [50], // مرقس, 16 chapters
  start: start ?? _d(2026, 12, 1),
  createdAt: DateTime(2020),
  value: days,
);

Set<int> _readDays(ReadingSchedule s, Iterable<int> days) => {
  for (final d in days)
    for (final c in s.days[d]) c.key,
};

void main() {
  group('splitting', () {
    test('N days: every chapter once, in order, sizes differ by one', () {
      final s = _mark(5);
      expect(s.dayCount, 5);
      final flat = [for (final d in s.days) ...d];
      expect(flat.map((c) => c.chapter), [for (var i = 1; i <= 16; i++) i]);
      final sizes = s.days.map((d) => d.length).toSet();
      expect(sizes.length <= 2 && sizes.every((n) => n == 3 || n == 4), isTrue);
    });

    test('K a day', () {
      final s = ReadingSchedule(
        books: const [50],
        start: _d(2026, 12, 1),
        createdAt: DateTime(2020),
        byDays: false,
        value: 5,
      );
      expect(s.days.map((d) => d.length), [5, 5, 5, 1]);
    });

    test('more days than chapters → one a day', () {
      expect(_mark(100).dayCount, 16);
    });

    test('several books keep their order; additions use their numbers', () {
      final s = ReadingSchedule(
        books: const [42, 74], // تتمة أستير (10–16), يهوذا
        start: _d(2026, 12, 1),
        createdAt: DateTime(2020),
        byDays: false,
        value: 100,
      );
      expect(s.days.single.map((c) => c.chapter), [
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        1,
      ]);
    });

    test('label groups runs: "مرقس ١–٤"', () {
      final s = _mark(4);
      expect(ReadingSchedule.label(s.days[0]), 'مرقس ١–٤');
      expect(
        ReadingSchedule.label(const [PlanChapter(50, 16), PlanChapter(51, 1)]),
        'مرقس ١٦ · لوقا ١',
      );
    });
  });

  group('progress', () {
    final s = _mark(8); // 2 a day, Dec 1..8
    final today = _d(2026, 12, 5); // day 4

    test('states, behind, first missed, streak', () {
      final read = {
        ..._readDays(s, [0, 2, 3]),
        s.days[1].first.key,
      };
      expect(s.stateOf(0, read, today), DayState.done);
      expect(s.stateOf(1, read, today), DayState.partial);
      expect(s.stateOf(4, read, today), DayState.today);
      expect(s.stateOf(5, read, today), DayState.future);
      expect(s.behind(read, today), 1);
      expect(s.firstMissed(read, today), 1);
      // Today still open → counts up to yesterday.
      expect(s.streak(read, today), 2);
      expect(
        s.streak({
          ...read,
          ..._readDays(s, [4]),
        }, today),
        3,
      );
    });

    test('before the start nothing is behind', () {
      expect(s.behind({}, _d(2026, 11, 20)), 0);
      expect(s.streak({}, _d(2026, 11, 20)), 0);
    });
  });

  group('reminder', () {
    final s = _mark(8).copyWith(reminderMinutes: 21 * 60);

    test('today when not read, before the time; done days are skipped', () {
      final now = DateTime(2026, 12, 3, 10); // day 2
      final read = _readDays(s, [0, 1, 3]);
      final p = ReadingScheduleReminder.plan(s, read, now);
      expect(p.first.$1, 0); // today
      expect(p.first.$3, contains('مرقس ٥–٦'));
      // Day 3 (tomorrow) is done already → no reminder that day.
      expect(p.map((e) => e.$1), isNot(contains(1)));
      // Only up to the last day (day 7 = Dec 8 → offset 5).
      expect(p.last.$1, 5);
    });

    test('nothing today once it is read or the time passed', () {
      final read = _readDays(s, [0, 1, 2]);
      expect(
        ReadingScheduleReminder.plan(
          s,
          read,
          DateTime(2026, 12, 3, 10),
        ).map((e) => e.$1),
        isNot(contains(0)),
      );
      expect(
        ReadingScheduleReminder.plan(
          s,
          {},
          DateTime(2026, 12, 3, 22),
        ).map((e) => e.$1),
        isNot(contains(0)),
      );
    });

    test('behind → a "still waiting" message', () {
      final p = ReadingScheduleReminder.plan(s, {}, DateTime(2026, 12, 3, 10));
      expect(p.first.$2, contains('مستنياك'));
    });
  });

  group('saved + linked to chapters', () {
    setUpAll(() {
      sqfliteFfiInit();
      ReadingDb.factoryOverride = databaseFactoryFfi;
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      ReadingDb.pathOverride =
          '${Directory.systemTemp.createTempSync('plan').path}/user_data.db';
    });

    test('round trip, and only chapters read after it started count', () async {
      await ReadingDb.setChapterRead(50, 1, true); // before the schedule
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final now = DateTime.now();
      final s = ReadingSchedule(
        books: const [50],
        start: DateTime(now.year, now.month, now.day),
        createdAt: now,
        value: 8,
      );
      await ReadingSchedules.save(s);
      final back = (await ReadingSchedules.current())!;
      expect(back.books, [50]);
      expect(back.dayCount, 8);

      expect(await ReadingSchedules.readFor(back), isEmpty);
      // On the chapter page → counts here.
      await ReadingDb.setChapterRead(50, 2, true);
      expect(await ReadingSchedules.readFor(back), {50002});
      // Marking day 0 here marks its chapters on the chapter pages.
      await ReadingSchedules.setDay(back, 0, true);
      expect(await ReadingDb.readChapters(50), containsAll([1, 2]));
      expect(back.isDone(0, await ReadingSchedules.readFor(back)), isTrue);
    });
  });

  group('screens', () {
    setUpAll(() {
      sqfliteFfiInit();
      ReadingDb.factoryOverride = databaseFactoryFfi;
    });

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ReadingDb.pathOverride =
          '${Directory.systemTemp.createTempSync('planui').path}/user_data.db';
    });

    Future<void> pump(WidgetTester t, Widget w) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: w),
        ),
      );
    }

    testWidgets('no schedule → invitation', (t) async {
      await pump(t, const ReadingScheduleScreen());
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pumpAndSettle();
      expect(find.text('اعمل جدول قرايتك'), findsOneWidget);
      expect(find.text('ابدأ جدول جديد'), findsOneWidget);
    });

    testWidgets('builder: quick pick → preview', (t) async {
      await pump(t, const ScheduleBuilderScreen());
      await t.pumpAndSettle();
      expect(find.text('لسه مااخترتش'), findsOneWidget);
      await t.tap(find.text('الأناجيل').first);
      await t.pumpAndSettle();
      expect(find.text('اخترت ٤ سفر'), findsOneWidget);
      // 89 chapters over 30 days.
      await t.scrollUntilVisible(
        find.textContaining('٨٩ أصحاح على ٣٠ يوم'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('٨٩ أصحاح على ٣٠ يوم'), findsOneWidget);
      // From, to, and chapters a day together; no today/tomorrow choice.
      expect(find.text('من'), findsOneWidget);
      expect(find.text('لحد'), findsOneWidget);
      expect(find.text('بكرة'), findsNothing);
      expect(find.text('حوالي ٣'), findsOneWidget); // 89 / 30

      // Chapters a day: 89 at 5 a day → 18 days, the last day moves.
      await t.tap(find.text('٥ أصحاحات'));
      await t.pumpAndSettle();
      expect(find.textContaining('٨٩ أصحاح على ١٨ يوم'), findsOneWidget);
      final end = DateTime.now().add(const Duration(days: 17));
      expect(find.text(arabicDate(end)), findsWidgets);
      // The stepper goes on from there: 6 a day → 15 days.
      await t.tap(find.bySemanticsLabel('أكتر'));
      await t.pumpAndSettle();
      expect(find.textContaining('٨٩ أصحاح على ١٥ يوم'), findsOneWidget);
    });

    testWidgets('schedule: today\'s portion, mark it done', (t) async {
      final now = DateTime.now();
      await t.runAsync(
        () => ReadingSchedules.save(
          ReadingSchedule(
            books: const [51], // لوقا: not touched by the tests above
            start: DateTime(now.year, now.month, now.day),
            createdAt: now.subtract(const Duration(minutes: 1)),
            value: 8,
          ),
        ),
      );
      await pump(t, const ReadingScheduleScreen());
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pumpAndSettle();

      expect(find.text('نصيب النهارده'), findsOneWidget);
      expect(find.text('اليوم ١ من ٨'), findsOneWidget);
      expect(find.text('لوقا ١'), findsWidgets);

      await t.ensureVisible(find.text('علّم إني خلّصت نصيب النهارده'));
      await t.tap(find.text('علّم إني خلّصت نصيب النهارده'));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pumpAndSettle();
      expect(find.text('خلّصته'), findsWidgets);
      expect(
        await t.runAsync(() => ReadingDb.readChapters(51)),
        containsAll([1, 2, 3]),
      );
      // Each day lists its chapters.
      expect(find.text('لوقا ٤–٦'), findsOneWidget);
    });

    testWidgets('edit: opens filled in and keeps the progress', (t) async {
      final created = DateTime(2026, 12, 1, 10);
      final old = ReadingSchedule(
        books: const [51],
        start: DateTime(2026, 12, 1),
        createdAt: created,
        value: 8,
        reminderOn: false,
      );
      await t.runAsync(() => ReadingSchedules.save(old));
      await pump(
        t,
        Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(
              MaterialPageRoute<void>(
                builder: (_) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: ScheduleBuilderScreen(editing: old),
                ),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.text('عدّل الجدول'), findsOneWidget);
      expect(find.text('اخترت ١ سفر'), findsOneWidget);
      expect(find.text('احفظ'), findsOneWidget);
      await t.scrollUntilVisible(
        find.textContaining('٢٤ أصحاح على ٨ أيام'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      // Per day instead: 4 a day → 6 days, same start, same progress.
      await t.tap(find.text('٤ أصحاحات'));
      await t.pumpAndSettle();
      await t.tap(find.text('احفظ'));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pumpAndSettle();
      final s = (await t.runAsync(ReadingSchedules.current))!;
      expect(s.byDays, isFalse);
      expect(s.value, 4);
      expect(s.dayCount, 6);
      expect(s.start, DateTime(2026, 12, 1));
      expect(s.createdAt, created);
    });
  });
}
