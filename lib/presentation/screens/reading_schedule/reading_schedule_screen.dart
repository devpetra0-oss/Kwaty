import 'package:flutter/material.dart';

import '../../../data/services/daily_reminder.dart';
import '../../../data/services/reading_db.dart';
import '../../../data/services/reading_schedule.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../bible/bible_books_screen.dart' show arDigits;
import '../daily/daily_common.dart' show arabicDate;
import '../live/live_common.dart' show arTime;
import 'schedule_widgets.dart';

/// «جدول قرايتي»: progress, today's portion, every day, the reminder.
/// Chapters marked read here or on the chapter page show up on both.
class ReadingScheduleScreen extends StatefulWidget {
  const ReadingScheduleScreen({super.key});

  @override
  State<ReadingScheduleScreen> createState() => _ReadingScheduleScreenState();
}

class _ReadingScheduleScreenState extends State<ReadingScheduleScreen> {
  ReadingSchedule? _s;
  Set<int> _read = {};
  bool _loaded = false;
  bool _allDays = false;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    ReadingDb.changes.addListener(_load);
    ReadingSchedules.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_load);
    ReadingSchedules.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final s = await ReadingSchedules.current();
    final read = s == null ? <int>{} : await ReadingSchedules.readFor(s);
    if (!mounted) return;
    setState(() {
      _s = s;
      _read = read;
      _loaded = true;
    });
  }

  void _openChapter(PlanChapter c) => Navigator.of(context).pushNamed(
    Routes.chapter,
    arguments: {'bookId': c.book, 'bookName': c.bookName, 'chapter': c.chapter},
  );

  Future<void> _toggleChapter(PlanChapter c) async {
    final read = !_read.contains(c.key);
    setState(() => read ? _read.add(c.key) : _read.remove(c.key));
    await ReadingDb.setChapterRead(c.book, c.chapter, read);
  }

  Future<void> _setDay(int day, bool read) async {
    final s = _s!;
    setState(() {
      for (final c in s.days[day]) {
        read ? _read.add(c.key) : _read.remove(c.key);
      }
    });
    await ReadingSchedules.setDay(s, day, read);
    if (!mounted) return;
    if (read) {
      final last = day == s.dayCount - 1;
      qToast(
        context,
        last ? 'برافو! خلّصت الجدول كله 🎉' : 'برافو! خلّصت نصيب اليوم',
      );
    }
  }

  Future<void> _menu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: QC.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QListTile(
                icon:
                    '<path d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
                title: 'عدّل الجدول',
                subtitle: 'الأسفار، المدة، التذكير. اللي قريته هيفضل متعلّم',
                onTap: () => Navigator.of(c).pop('edit'),
              ),
              QListTile(
                icon: iPlus,
                title: 'جدول جديد',
                subtitle: 'بدل الجدول ده',
                onTap: () => Navigator.of(c).pop('new'),
              ),
              QListTile(
                icon:
                    '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
                title: 'امسح الجدول',
                iconFg: QC.red,
                onTap: () => Navigator.of(c).pop('delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'edit') {
      Navigator.of(context).pushNamed(Routes.readingScheduleNew, arguments: _s);
      return;
    }
    if (choice == 'new') {
      Navigator.of(context).pushNamed(Routes.readingScheduleNew);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: QC.surface,
        title: Text('امسح الجدول', style: QT.kufi(17)),
        content: Text(
          'هيتمسح الجدول والتذكير بتاعه. الأصحاحات اللي علّمت إنك قريتها هتفضل متعلّمة.',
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
              'امسحه',
              style: QT.plex(14, w: FontWeight.w700, c: QC.red),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await ReadingSchedules.remove();
  }

  Future<void> _pickTime() async {
    final s = _s!;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: s.reminderMinutes ~/ 60,
        minute: s.reminderMinutes % 60,
      ),
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: Theme.of(c).colorScheme.copyWith(primary: QC.brown),
        ),
        child: child!,
      ),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    await ReadingSchedules.save(
      s.copyWith(reminderMinutes: m, reminderOn: true),
    );
    await DailyReminder.askPermission();
    if (mounted) {
      qToast(context, 'هنفكّرك الساعة ${arTime(m)} لو لسه ماقريتش');
    }
  }

  Future<void> _setReminder(bool on) async {
    await ReadingSchedules.save(_s!.copyWith(reminderOn: on));
    if (on) await DailyReminder.askPermission();
  }

  void _openDay(int day) {
    final s = _s!;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: QC.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final done = s.isDone(day, _read);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: QC.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'اليوم ${arDigits(day + 1)}',
                    style: QT.kufi(18, w: FontWeight.w800),
                  ),
                  Text(
                    arabicDate(s.dateOf(day)),
                    style: QT.plex(13, c: QC.muted),
                  ),
                  const SizedBox(height: 12),
                  for (final ch in s.days[day])
                    _ChapterRow(
                      chapter: ch,
                      read: _read.contains(ch.key),
                      onToggle: () async {
                        await _toggleChapter(ch);
                        setSheet(() {});
                      },
                      onOpen: () {
                        Navigator.of(c).pop();
                        _openChapter(ch);
                      },
                    ),
                  const SizedBox(height: 12),
                  done
                      ? QButton.outline(
                          label: 'شيل علامة إني خلّصته',
                          fg: QC.muted,
                          height: 50,
                          onTap: () async {
                            await _setDay(day, false);
                            setSheet(() {});
                          },
                        )
                      : QButton(
                          label: 'خلّصت اليوم ده',
                          leadingIcon: iCheck,
                          height: 50,
                          onTap: () async {
                            await _setDay(day, true);
                            if (c.mounted) Navigator.of(c).pop();
                          },
                        ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'جدول قرايتي',
            subtitle: s?.title,
            trailing: s == null
                ? null
                : QSquareButton(icon: iMore, semantic: 'خيارات', onTap: _menu),
          ),
          Expanded(
            child: !_loaded
                ? const SizedBox()
                : s == null
                ? _Empty(
                    onCreate: () => Navigator.of(
                      context,
                    ).pushNamed(Routes.readingScheduleNew),
                  )
                : _body(s),
          ),
        ],
      ),
    );
  }

  Widget _body(ReadingSchedule s) {
    final today = _today;
    final t = s.indexOf(today);
    final all = s.chapters;
    final readCount = all.where((c) => _read.contains(c.key)).length;
    final behind = s.behind(_read, today);
    final missed = s.firstMissed(_read, today);
    final streak = s.streak(_read, today);
    final finished = readCount == all.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        _Hero(
          progress: all.isEmpty ? 0 : readCount / all.length,
          dayLine: t < 0
              ? 'يبدأ ${arabicDate(s.start)}'
              : t >= s.dayCount
              ? 'خلصت أيام الجدول'
              : 'اليوم ${arDigits(t + 1)} من ${arDigits(s.dayCount)}',
          streak: streak,
          chaptersLine:
              '${arDigits(readCount)} من ${chaptersCount(all.length)}',
          endLine: 'آخر يوم: ${arabicDate(s.end)}',
        ),
        const SizedBox(height: 14),
        if (finished)
          _Banner(
            color: QC.greenSoft,
            fg: QC.greenText,
            icon: iCheck,
            text: 'برافو! خلّصت الجدول كله. تقدر تعمل جدول جديد من ⋮',
          )
        else if (behind > 0 && missed != null)
          _Banner(
            color: QC.roseSoft,
            fg: QC.red,
            icon: iCalendar,
            text:
                'متأخر ${daysPhrase(behind)} · كمّل من اليوم ${arDigits(missed + 1)}',
            onTap: () => _openDay(missed),
          ),
        if (finished || behind > 0) const SizedBox(height: 14),
        if (t >= 0 && t < s.dayCount) ...[
          _todayCard(s, t),
          const SizedBox(height: 22),
        ],
        QSectionTitle('كل الأيام'),
        const SizedBox(height: 10),
        _legend(),
        const SizedBox(height: 12),
        _dayList(s, today),
        const SizedBox(height: 22),
        QSectionTitle('التذكير'),
        const SizedBox(height: 10),
        _reminderCard(s),
      ],
    );
  }

  Widget _todayCard(ReadingSchedule s, int t) {
    final done = s.isDone(t, _read);
    return QCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      borderColor: done ? QC.greenBorder : QC.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              QIconBox(
                icon: iBook,
                size: 40,
                iconSize: 20,
                bg: done ? QC.greenSoft : QC.goldSoft,
                fg: done ? QC.greenText : QC.brown,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نصيب النهارده',
                      style: QT.kufi(16, w: FontWeight.w800),
                    ),
                    Text(
                      arabicDate(s.dateOf(t)),
                      style: QT.plex(12.5, c: QC.muted),
                    ),
                  ],
                ),
              ),
              if (done)
                QPill(
                  'خلّصته',
                  bg: QC.greenSoft,
                  fg: QC.greenText,
                  fontSize: 12.5,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final ch in s.days[t])
            _ChapterRow(
              chapter: ch,
              read: _read.contains(ch.key),
              onToggle: () => _toggleChapter(ch),
              onOpen: () => _openChapter(ch),
            ),
          const SizedBox(height: 8),
          if (!done) ...[
            QButton(
              label:
                  'اقرا ${s.days[t].firstWhere((c) => !_read.contains(c.key)).label}',
              icon: QI.chevron,
              height: 50,
              onTap: () => _openChapter(
                s.days[t].firstWhere((c) => !_read.contains(c.key)),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => _setDay(t, true),
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              child: Text(
                'علّم إني خلّصت نصيب النهارده',
                style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _legend() {
    Widget item(Color c, String t, {Color? ring}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: ring == null ? null : Border.all(color: ring, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(t, style: QT.plex(12, c: QC.muted)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(QC.green, 'خلّصته'),
        item(QC.goldSoft, 'جزء', ring: QC.gold),
        item(QC.roseSoft, 'فاتك'),
        item(QC.surface, 'النهارده', ring: QC.brown),
        item(QC.tan, 'لسه'),
      ],
    );
  }

  /// Every day with its date and chapters. Long plans show a week around
  /// today first.
  Widget _dayList(ReadingSchedule s, DateTime today) {
    const window = 7;
    final n = s.dayCount;
    final short = n <= window + 3;
    final from = short || _allDays
        ? 0
        : (s.indexOf(today) - 1).clamp(0, n - window);
    final to = short || _allDays ? n : from + window;
    return Column(
      children: [
        QCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (var d = from; d < to; d++) ...[
                if (d > from) Divider(height: 1, color: QC.border, indent: 64),
                _DayRow(
                  day: d,
                  date: s.dateOf(d),
                  label: ReadingSchedule.label(s.days[d]),
                  state: s.stateOf(d, _read, today),
                  onTap: () => _openDay(d),
                ),
              ],
            ],
          ),
        ),
        if (!short)
          TextButton(
            onPressed: () => setState(() => _allDays = !_allDays),
            child: Text(
              _allDays ? 'اعرض أقل' : 'اعرض كل الأيام (${arDigits(n)})',
              style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
            ),
          ),
      ],
    );
  }

  Widget _reminderCard(ReadingSchedule s) => QCard(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'فكّرني لو ماقريتش',
                    style: QT.plex(15, w: FontWeight.w700),
                  ),
                  Text(
                    'إشعار لو اليوم عدّى ولسه نصيبه ماخلصش',
                    style: QT.plex(12, c: QC.muted),
                  ),
                ],
              ),
            ),
            Switch(
              value: s.reminderOn,
              activeThumbColor: QC.white,
              activeTrackColor: QC.brown,
              onChanged: _setReminder,
            ),
          ],
        ),
        if (s.reminderOn)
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
                    arTime(s.reminderMinutes),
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
}

/// One day of the plan: its dot, date and what to read.
class _DayRow extends StatelessWidget {
  final int day;
  final DateTime date;
  final String label;
  final DayState state;
  final VoidCallback onTap;
  const _DayRow({
    required this.day,
    required this.date,
    required this.label,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final today = state == DayState.today;
    return QTap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: [
            SizedBox(
              width: 38,
              height: 38,
              child: ExcludeSemantics(
                child: DayDot(day: day, state: state),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: QT.plex(
                      14.5,
                      w: today ? FontWeight.w800 : FontWeight.w700,
                      c: state == DayState.done ? QC.muted : QC.text,
                    ),
                  ),
                  Text(
                    '${arabicDate(date)} · ${DayDot.stateLabel(state)}',
                    style: QT.plex(12, c: today ? QC.brown : QC.muted),
                  ),
                ],
              ),
            ),
            QIcon(QI.chevron, size: 16, color: QC.muted),
          ],
        ),
      ),
    );
  }
}

/// Brown card: ring with the percent, the day, streak and chapters.
class _Hero extends StatelessWidget {
  final double progress;
  final String dayLine;
  final int streak;
  final String chaptersLine;
  final String endLine;
  const _Hero({
    required this.progress,
    required this.dayLine,
    required this.streak,
    required this.chaptersLine,
    required this.endLine,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: QC.dark
              ? const [Color(0xFF4A1E14), Color(0xFF2A120C)]
              : const [Color(0xFF8B3A26), Color(0xFF5E2316)],
        ),
        border: QC.dark ? Border.all(color: const Color(0x40E07F5C)) : null,
      ),
      child: Row(
        children: [
          ProgressRing(
            value: progress,
            size: 104,
            stroke: 10,
            color: const Color(0xFFE8B65A),
            track: Colors.white.withValues(alpha: 0.16),
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${arDigits(pct)}٪',
                  style: QT.kufi(24, w: FontWeight.w800, c: QC.white),
                ),
                Text(
                  'خلّصت',
                  style: QT.plex(11.5, c: QC.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dayLine,
                  style: QT.kufi(17, w: FontWeight.w800, c: QC.white),
                ),
                const SizedBox(height: 8),
                _stat(
                  iFlame,
                  streak == 0
                      ? 'ابدأ سلسلتك النهارده'
                      : '${daysPhrase(streak)} ورا بعض',
                ),
                const SizedBox(height: 5),
                _stat(iBook, chaptersLine),
                const SizedBox(height: 5),
                _stat(iCalendar, endLine),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String icon, String text) => Row(
    children: [
      QIcon(icon, size: 15, color: const Color(0xFFE8B65A)),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: QT.plex(13, c: QC.white.withValues(alpha: 0.9)),
        ),
      ),
    ],
  );
}

class _ChapterRow extends StatelessWidget {
  final PlanChapter chapter;
  final bool read;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  const _ChapterRow({
    required this.chapter,
    required this.read,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Semantics(
          button: true,
          checked: read,
          label: read ? 'شيل علامة ${chapter.label}' : 'علّم ${chapter.label}',
          child: QTap(
            onTap: onToggle,
            radius: 999,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: CheckCircle(checked: read),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: QTap(
            onTap: onOpen,
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      chapter.label,
                      style: QT
                          .plex(
                            15,
                            w: FontWeight.w600,
                            c: read ? QC.muted : QC.text,
                          )
                          .copyWith(
                            decoration: read
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: QC.muted,
                          ),
                    ),
                  ),
                  Text('اقرا', style: QT.plex(12.5, c: QC.brown)),
                  const SizedBox(width: 2),
                  QIcon(QI.chevron, size: 16, color: QC.brown),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  final Color color;
  final Color fg;
  final String icon;
  final String text;
  final VoidCallback? onTap;
  const _Banner({
    required this.color,
    required this.fg,
    required this.icon,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => QCard(
    color: color,
    borderWidth: 0,
    radius: 16,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: onTap,
    child: Row(
      children: [
        QIcon(icon, size: 20, color: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: QT.plex(14, w: FontWeight.w700, c: fg),
          ),
        ),
        if (onTap != null) QIcon(QI.chevron, size: 16, color: fg),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  final VoidCallback onCreate;
  const _Empty({required this.onCreate});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
    children: [
      Center(
        child: ProgressRing(
          value: 0.66,
          size: 120,
          stroke: 11,
          color: QC.gold,
          track: QC.tan,
          center: QIcon(iBook, size: 40, color: QC.brown),
        ),
      ),
      const SizedBox(height: 22),
      Text(
        'اعمل جدول قرايتك',
        textAlign: TextAlign.center,
        style: QT.kufi(22, w: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Text(
        'اختار الأسفار اللي عايز تقراها وفي قد إيه، وإحنا نقسّمها على الأيام ونفكّرك لو يوم فاتك.',
        textAlign: TextAlign.center,
        style: QT.plex(14.5, c: QC.muted).copyWith(height: 1.7),
      ),
      const SizedBox(height: 22),
      for (final (icon, text) in const [
        (iCalendar, 'نصيب كل يوم قدامك'),
        (iCheck, 'علّم إنك قريت، أو خلّص الأصحاح وهيتعلّم لوحده'),
        (QI.bell, 'تذكير لو النهار عدّى ومقريتش'),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: QCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                QIconBox(
                  icon: icon,
                  size: 36,
                  iconSize: 18,
                  bg: QC.goldSoft,
                  fg: QC.brown,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text, style: QT.plex(14, w: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 14),
      QButton(
        label: 'ابدأ جدول جديد',
        leadingIcon: iPlus,
        height: 54,
        fontSize: 17,
        onTap: onCreate,
      ),
    ],
  );
}
