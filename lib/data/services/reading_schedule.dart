import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/screens/bible/bible_books_screen.dart'
    show bibleBookById, arDigits;
import 'reading_db.dart';

/// One chapter of the schedule.
@immutable
class PlanChapter {
  final int book;
  final int chapter;
  const PlanChapter(this.book, this.chapter);

  /// Same key as [ReadingDb.readSince].
  int get key => book * 1000 + chapter;

  String get bookName => bibleBookById(book)?.name ?? '';

  /// "متى ٥"
  String get label => '$bookName ${arDigits(chapter)}';

  @override
  bool operator ==(Object other) =>
      other is PlanChapter && other.book == book && other.chapter == chapter;

  @override
  int get hashCode => key;
}

/// How a day of the schedule stands.
enum DayState { done, partial, missed, today, future }

/// «جدول قرايتي»: the books someone chose, split over days.
///
/// Days are computed from the plan (nothing per day is stored). A chapter
/// counts as read when it was marked read — here or on the chapter page —
/// after the schedule started ([ReadingDb.readSince]).
@immutable
class ReadingSchedule {
  /// Bible book ids, in reading order.
  final List<int> books;

  /// First day (date only).
  final DateTime start;

  /// When it was made: chapters read before it don't count.
  final DateTime createdAt;

  /// true: [value] is the number of days; false: chapters a day.
  final bool byDays;
  final int value;

  final bool reminderOn;
  final int reminderMinutes; // time of day

  const ReadingSchedule({
    required this.books,
    required this.start,
    required this.createdAt,
    this.byDays = true,
    required this.value,
    this.reminderOn = true,
    this.reminderMinutes = defaultReminderMinutes,
  });

  static const defaultReminderMinutes = 21 * 60; // ٩ م

  /// Every chapter, in order.
  List<PlanChapter> get chapters => [
    for (final id in books)
      for (final c in bibleBookById(id)?.chapterList ?? const <int>[])
        PlanChapter(id, c),
  ];

  /// The chapters of each day.
  List<List<PlanChapter>> get days => split(chapters, byDays, value);

  /// Even split: N days (sizes differ by one at most), or K chapters a day.
  static List<List<PlanChapter>> split(
    List<PlanChapter> all,
    bool byDays,
    int value,
  ) {
    if (all.isEmpty || value < 1) return const [];
    if (!byDays) {
      return [
        for (var i = 0; i < all.length; i += value)
          all.sublist(i, (i + value).clamp(0, all.length)),
      ];
    }
    final n = value.clamp(1, all.length);
    return [
      for (var i = 0; i < n; i++)
        all.sublist((i * all.length) ~/ n, ((i + 1) * all.length) ~/ n),
    ];
  }

  int get dayCount => days.length;

  DateTime get end => dateOf(dayCount - 1);

  DateTime dateOf(int day) =>
      DateTime(start.year, start.month, start.day + day);

  /// Day index for [date] (may be < 0 or ≥ [dayCount]).
  int indexOf(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

  /// "متى ٥–٧ · مرقس ١"
  static String label(List<PlanChapter> day) {
    final parts = <String>[];
    var i = 0;
    while (i < day.length) {
      var j = i;
      while (j + 1 < day.length &&
          day[j + 1].book == day[i].book &&
          day[j + 1].chapter == day[j].chapter + 1) {
        j++;
      }
      final a = day[i], b = day[j];
      parts.add(
        i == j
            ? a.label
            : '${a.bookName} ${arDigits(a.chapter)}–${arDigits(b.chapter)}',
      );
      i = j + 1;
    }
    return parts.join(' · ');
  }

  /// A short name: "متى · مرقس" / "العهد الجديد" / "١٢ سفر".
  String get title {
    final ids = books.toSet();
    final nt = [for (var i = 49; i <= 75; i++) i];
    final ot = [for (var i = 1; i <= 39; i++) i];
    if (ids.containsAll(ot) && ids.containsAll(nt)) return 'الكتاب المقدس';
    if (ids.length == nt.length && ids.containsAll(nt)) return 'العهد الجديد';
    if (ids.length <= 3) {
      return [for (final b in books) bibleBookById(b)?.name ?? ''].join(' · ');
    }
    return '${arDigits(ids.length)} سفر';
  }

  DayState stateOf(int day, Set<int> read, DateTime today) {
    final chs = days[day];
    final n = chs.where((c) => read.contains(c.key)).length;
    if (n == chs.length) return DayState.done;
    final t = indexOf(today);
    if (day < t) return n > 0 ? DayState.partial : DayState.missed;
    if (day == t) return n > 0 ? DayState.partial : DayState.today;
    return n > 0 ? DayState.partial : DayState.future;
  }

  bool isDone(int day, Set<int> read) =>
      days[day].every((c) => read.contains(c.key));

  /// Past days (before today) not finished.
  int behind(Set<int> read, DateTime today) {
    final t = indexOf(today).clamp(0, dayCount);
    var n = 0;
    for (var d = 0; d < t; d++) {
      if (!isDone(d, read)) n++;
    }
    return n;
  }

  /// First unfinished day up to today, or null.
  int? firstMissed(Set<int> read, DateTime today) {
    final t = indexOf(today).clamp(0, dayCount);
    for (var d = 0; d < t; d++) {
      if (!isDone(d, read)) return d;
    }
    return null;
  }

  /// Finished days in a row, ending today (or yesterday while today's
  /// portion is still open).
  int streak(Set<int> read, DateTime today) {
    var d = indexOf(today).clamp(-1, dayCount - 1);
    if (d >= 0 && !isDone(d, read)) d--;
    var n = 0;
    while (d >= 0 && isDone(d, read)) {
      n++;
      d--;
    }
    return n;
  }

  ReadingSchedule copyWith({bool? reminderOn, int? reminderMinutes}) =>
      ReadingSchedule(
        books: books,
        start: start,
        createdAt: createdAt,
        byDays: byDays,
        value: value,
        reminderOn: reminderOn ?? this.reminderOn,
        reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      );

  Map<String, Object?> toJson() => {
    'books': books,
    'start': start.toIso8601String().substring(0, 10),
    'created_at': createdAt.millisecondsSinceEpoch,
    'by_days': byDays,
    'value': value,
    'reminder_on': reminderOn,
    'reminder_minutes': reminderMinutes,
  };

  static ReadingSchedule? fromJson(Map<String, Object?> j) {
    final books = [
      for (final b in (j['books'] as List? ?? const []))
        if (b is num) b.toInt(),
    ];
    final start = DateTime.tryParse('${j['start']}');
    final value = (j['value'] as num?)?.toInt() ?? 0;
    if (books.isEmpty || start == null || value < 1) return null;
    return ReadingSchedule(
      books: books,
      start: DateTime(start.year, start.month, start.day),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (j['created_at'] as num?)?.toInt() ?? 0,
      ),
      byDays: j['by_days'] as bool? ?? true,
      value: value,
      reminderOn: j['reminder_on'] as bool? ?? true,
      reminderMinutes:
          (j['reminder_minutes'] as num?)?.toInt() ?? defaultReminderMinutes,
    );
  }
}

/// The saved schedule (one at a time), on the phone.
class ReadingSchedules {
  ReadingSchedules._();

  static const _key = 'reading_schedule.v1';

  /// Bumped when the schedule is made, changed or removed.
  static final changes = ValueNotifier<int>(0);

  static Future<ReadingSchedule?> current() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return null;
    try {
      return ReadingSchedule.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(ReadingSchedule s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(s.toJson()));
    changes.value++;
  }

  static Future<void> remove() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
    changes.value++;
  }

  /// What was read since [s] started.
  static Future<Set<int>> readFor(ReadingSchedule s) =>
      ReadingDb.readSince(s.createdAt);

  /// Marks every chapter of [day] read (or not). The chapter pages show it
  /// too.
  static Future<void> setDay(ReadingSchedule s, int day, bool read) async {
    for (final c in s.days[day]) {
      await ReadingDb.setChapterRead(c.book, c.chapter, read);
    }
  }
}
