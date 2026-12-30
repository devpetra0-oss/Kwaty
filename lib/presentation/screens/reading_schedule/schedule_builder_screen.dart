import 'package:flutter/material.dart';

import '../../../data/services/daily_reminder.dart';
import '../../../data/services/reading_schedule.dart';
import '../../design/q_kit.dart';
import '../bible/bible_books_screen.dart';
import '../daily/daily_common.dart' show arabicDate;
import '../live/live_common.dart' show arTime;
import 'schedule_widgets.dart';

/// «جدول جديد»: pick the books, how long, when to start and the reminder.
/// With [editing] it opens filled in («عدّل الجدول») and keeps the progress.
class ScheduleBuilderScreen extends StatefulWidget {
  final ReadingSchedule? editing;
  const ScheduleBuilderScreen({super.key, this.editing});

  @override
  State<ScheduleBuilderScreen> createState() => _ScheduleBuilderScreenState();
}

class _ScheduleBuilderScreenState extends State<ScheduleBuilderScreen> {
  static final _quick = <(String, List<int>)>[
    ('العهد الجديد', [for (var i = 49; i <= 75; i++) i]),
    ('الأناجيل', [49, 50, 51, 52]),
    ('المزامير', [19]),
    ('الأمثال', [20]),
    ('العهد القديم', [for (var i = 1; i <= 48; i++) i]),
    ('الكتاب كله', [for (var i = 1; i <= 75; i++) i]),
  ];
  static const _perDayPicks = [1, 2, 3, 4, 5];

  final _books = <int>{};
  final _open = <String>{};

  /// true: from a date to a date; false: chapters a day from a date.
  bool _byDays = true;
  late DateTime _start = _today;
  late DateTime _end = _today.add(const Duration(days: 29));
  int _perDay = 3;
  bool _reminder = true;
  int _minutes = ReadingSchedule.defaultReminderMinutes;
  bool _saving = false;

  List<int> get _ordered => _books.toList()..sort();

  bool get _isEdit => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e == null) return;
    _books.addAll(e.books);
    _byDays = e.byDays;
    _start = e.start;
    if (e.byDays) {
      _end = e.end;
    } else {
      _perDay = e.value.clamp(1, 50);
      _end = e.end;
    }
    _reminder = e.reminderOn;
    _minutes = e.reminderMinutes;
  }

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Days from [_start] to [_end], both counted.
  int get _rangeDays =>
      DateTime.utc(
        _end.year,
        _end.month,
        _end.day,
      ).difference(DateTime.utc(_start.year, _start.month, _start.day)).inDays +
      1;

  int get _total => [
    for (final id in _books) bibleBookById(id)?.chapterList.length ?? 0,
  ].fold(0, (a, b) => a + b);

  ReadingSchedule _draft() {
    return ReadingSchedule(
      books: _ordered,
      start: _start,
      // Editing keeps what was already read.
      createdAt: widget.editing?.createdAt ?? DateTime.now(),
      byDays: _byDays,
      value: _byDays ? _rangeDays.clamp(1, _total.clamp(1, 100000)) : _perDay,
      reminderOn: _reminder,
      reminderMinutes: _minutes,
    );
  }

  void _toggleSet(List<int> ids) => setState(() {
    if (ids.every(_books.contains)) {
      _books.removeAll(ids);
    } else {
      _books.addAll(ids);
    }
  });

  /// Up to two months back (or the edited plan's own start).
  DateTime get _earliestStart {
    final back = _today.subtract(const Duration(days: 60));
    final e = widget.editing?.start;
    return e != null && e.isBefore(back) ? e : back;
  }

  Future<DateTime?> _pickDate(DateTime initial, DateTime first) =>
      showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: _today.add(const Duration(days: 365 * 5)),
        builder: (c, child) => Theme(
          data: Theme.of(c).copyWith(
            colorScheme: Theme.of(c).colorScheme.copyWith(primary: QC.brown),
          ),
          child: child!,
        ),
      );

  /// Chapters a day now: the one picked, or the dates' share (rounded up).
  int get _shownPerDay {
    final total = _total;
    if (!_byDays || total == 0) return _perDay;
    return (total / _rangeDays.clamp(1, total)).ceil();
  }

  /// The share isn't the same every day.
  bool get _uneven {
    final total = _total;
    return _byDays && total > 0 && total % _rangeDays.clamp(1, total) != 0;
  }

  /// Last day now: the one picked, or where chapters a day end.
  DateTime get _shownEnd {
    final total = _total;
    if (_byDays || total == 0) return _end;
    return _start.add(Duration(days: (total / _perDay).ceil() - 1));
  }

  /// Picking chapters a day moves the last day.
  void _setPerDay(int v) => setState(() {
    _perDay = v.clamp(1, 50);
    _byDays = false;
  });

  Future<void> _pickStart() async {
    final d = await _pickDate(_start, _earliestStart);
    if (d == null) return;
    setState(() {
      // Keep the same length when the start moves past the end.
      final len = _rangeDays;
      _start = d;
      if (_byDays && _end.isBefore(d)) _end = d.add(Duration(days: len - 1));
    });
  }

  Future<void> _pickEnd() async {
    final d = await _pickDate(_shownEnd, _start);
    if (d == null) return;
    // Picking the last day sets chapters a day.
    setState(() {
      _end = d;
      _byDays = true;
    });
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: Theme.of(c).colorScheme.copyWith(primary: QC.brown),
        ),
        child: child!,
      ),
    );
    if (t != null) setState(() => _minutes = t.hour * 60 + t.minute);
  }

  Future<void> _save() async {
    if (_books.isEmpty) {
      qToast(context, 'اختار سفر واحد على الأقل');
      return;
    }
    final old = _isEdit ? null : await ReadingSchedules.current();
    if (old != null && mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: QC.surface,
          title: Text('جدول جديد', style: QT.kufi(17)),
          content: Text(
            'الجدول الجديد هياخد مكان «${old.title}». الأصحاحات اللي قريتها هتفضل متعلّمة.',
            style: QT.plex(14, c: QC.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(d).pop(false),
              child: Text(
                'لأ',
                style: QT.plex(14, w: FontWeight.w700, c: QC.muted),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(d).pop(true),
              child: Text(
                'ابدأ الجديد',
                style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
              ),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _saving = true);
    await ReadingSchedules.save(_draft());
    if (_reminder) await DailyReminder.askPermission();
    if (!mounted) return;
    qToast(context, _isEdit ? 'اتعدّل الجدول' : 'جدولك جاهز، يلا نبدأ');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    final draft = _books.isEmpty ? null : _draft();
    return QPage(
      child: Column(
        children: [
          QHeader(title: _isEdit ? 'عدّل الجدول' : 'جدول جديد'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                _step('١', 'هتقرا إيه؟'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (name, ids) in _quick)
                      _Chip(
                        label: name,
                        selected: ids.every(_books.contains),
                        onTap: () => _toggleSet(ids),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final g in [...otGroups, ...ntGroups]) _group(g),
                const SizedBox(height: 18),
                _step('٢', 'المدة'),
                const SizedBox(height: 10),
                Text(
                  'اختار آخر يوم، أو كام أصحاح في اليوم، والتاني بيتحسب لوحده',
                  style: QT.plex(12.5, c: QC.muted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DateTile(
                        label: 'من',
                        date: _start,
                        onTap: _pickStart,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DateTile(
                        label: 'لحد',
                        date: _shownEnd,
                        onTap: _pickEnd,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _stepper(),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in _perDayPicks)
                      _Chip(
                        label: chaptersCount(v),
                        selected: !_byDays && _perDay == v,
                        onTap: () => _setPerDay(v),
                      ),
                  ],
                ),
                if (draft != null) ...[
                  const SizedBox(height: 12),
                  _preview(draft, total),
                ],
                const SizedBox(height: 18),
                _step('٣', 'التذكير'),
                const SizedBox(height: 10),
                _reminderCard(),
              ],
            ),
          ),
          _bottomBar(total),
        ],
      ),
    );
  }

  Widget _step(String n, String title) => Row(
    children: [
      Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: QC.brown, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(
          n,
          style: QT.plex(13, w: FontWeight.w800, c: QC.white),
        ),
      ),
      const SizedBox(width: 10),
      Text(title, style: QT.kufi(17, w: FontWeight.w800)),
    ],
  );

  Widget _group(BookGroup g) {
    final ids = [for (final b in g.books) b.id];
    final picked = ids.where(_books.contains).length;
    final open = _open.contains(g.title);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: QCard(
        padding: EdgeInsets.zero,
        radius: 16,
        borderColor: picked > 0 ? QC.gold : QC.border,
        child: Column(
          children: [
            QTap(
              radius: 16,
              onTap: () => setState(
                () => open ? _open.remove(g.title) : _open.add(g.title),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      checked: picked == ids.length,
                      label: 'اختار ${g.title} كله',
                      child: QTap(
                        radius: 999,
                        onTap: () => _toggleSet(ids),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: CheckCircle(
                            checked: picked == ids.length,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.title,
                            style: QT.plex(14.5, w: FontWeight.w700),
                          ),
                          Text(
                            picked == 0
                                ? g.count
                                : '${arDigits(picked)} من ${g.count}',
                            style: QT.plex(
                              12,
                              c: picked > 0 ? QC.brown : QC.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: QIcon(QI.chevron, size: 18, color: QC.muted),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: !open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final b in g.books)
                            if (b.chapterList.isNotEmpty)
                              _Chip(
                                label: b.name,
                                small: true,
                                selected: _books.contains(b.id),
                                onTap: () => setState(
                                  () => _books.contains(b.id)
                                      ? _books.remove(b.id)
                                      : _books.add(b.id),
                                ),
                              ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chapters a day.
  Widget _stepper() {
    final v = _shownPerDay;
    Widget btn(String icon, String label, VoidCallback? onTap) => QSquareButton(
      icon: icon,
      semantic: label,
      onTap: onTap,
      iconColor: QC.brown,
    );
    return QCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          btn(iMinus, 'أقل', v > 1 ? () => _setPerDay(v - 1) : null),
          Expanded(
            child: Column(
              children: [
                Text(
                  _uneven ? 'حوالي ${arDigits(v)}' : arDigits(v),
                  style: QT.kufi(28, w: FontWeight.w800, c: QC.brown),
                ),
                Text('أصحاح في اليوم', style: QT.plex(12.5, c: QC.muted)),
              ],
            ),
          ),
          btn(iPlus, 'أكتر', v < 50 ? () => _setPerDay(v + 1) : null),
        ],
      ),
    );
  }

  Widget _preview(ReadingSchedule d, int total) {
    final days = d.dayCount;
    final avg = total / days;
    final perDay = avg == avg.roundToDouble()
        ? chaptersCount(avg.round())
        : 'حوالي ${chaptersCount(avg.ceil())}';
    return QCard(
      color: QC.goldSoft,
      borderWidth: 0,
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          QIcon(iCalendar, size: 22, color: QC.brown),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${chaptersCount(total)} على ${daysPhrase(days)}: $perDay كل يوم، '
              'من ${arabicDate(d.start)} لحد ${arabicDate(d.end)}'
              '${_byDays && _rangeDays > days ? '\n(الأيام أكتر من الأصحاحات، فهتخلّص بدري)' : ''}',
              style: QT
                  .plex(13.5, w: FontWeight.w600, c: QC.brown)
                  .copyWith(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderCard() => QCard(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Column(
      children: [
        Row(
          children: [
            QIconBox(
              icon: QI.bell,
              size: 40,
              iconSize: 20,
              bg: QC.tan,
              fg: QC.brown,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'فكّرني لو ماقريتش',
                style: QT.plex(15, w: FontWeight.w700),
              ),
            ),
            Switch(
              value: _reminder,
              activeThumbColor: QC.white,
              activeTrackColor: QC.brown,
              onChanged: (v) => setState(() => _reminder = v),
            ),
          ],
        ),
        if (_reminder)
          QTap(
            onTap: _pickTime,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 8, 10),
              child: Row(
                children: [
                  const SizedBox(width: 52),
                  Expanded(
                    child: Text('الساعة', style: QT.plex(14, c: QC.muted)),
                  ),
                  QPill(
                    arTime(_minutes),
                    fontSize: 13.5,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _bottomBar(int total) => Container(
    padding: EdgeInsets.fromLTRB(
      20,
      12,
      20,
      12 + MediaQuery.paddingOf(context).bottom,
    ),
    decoration: BoxDecoration(
      color: QC.surface,
      border: Border(top: BorderSide(color: QC.border)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _books.isEmpty
                    ? 'لسه مااخترتش'
                    : 'اخترت ${arDigits(_books.length)} سفر',
                style: QT.plex(14, w: FontWeight.w700),
              ),
              Text(
                _books.isEmpty ? 'اختار من فوق' : chaptersCount(total),
                style: QT.plex(12, c: QC.muted),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 170,
          child: QButton(
            label: _isEdit ? 'احفظ' : 'ابدأ الجدول',
            icon: QI.chevron,
            height: 50,
            loading: _saving,
            onTap: _books.isEmpty ? null : _save,
          ),
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool small;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: QTap(
      onTap: onTap,
      radius: 999,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: small ? 12 : 14,
          vertical: small ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: selected ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? QC.brown : QC.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              QIcon(iCheck, size: 14, color: QC.white),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: QT.plex(
                small ? 13 : 13.5,
                w: FontWeight.w600,
                c: selected ? QC.white : QC.text,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "من · الأحد ١٥ نوفمبر ٢٠٢٦" — opens a calendar.
class _DateTile extends StatelessWidget {
  final String label;
  final DateTime date;
  final VoidCallback onTap;
  const _DateTile({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$label ${arabicDate(date)}',
    child: QCard(
      onTap: onTap,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          QIcon(iCalendar, size: 20, color: QC.brown),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: QT.plex(12, c: QC.muted)),
                Text(
                  arabicDate(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: QT.plex(14, w: FontWeight.w700),
                ),
                Text(arDigits(date.year), style: QT.plex(11.5, c: QC.muted)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
