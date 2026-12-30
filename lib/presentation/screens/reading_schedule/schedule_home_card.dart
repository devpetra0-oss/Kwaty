import 'package:flutter/material.dart';

import '../../../data/services/reading_db.dart';
import '../../../data/services/reading_schedule.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../bible/bible_books_screen.dart' show arDigits;
import 'schedule_widgets.dart';

/// Home: «جدول قرايتي» — today's portion and progress, or an invitation to
/// make one. Opens the schedule page.
class ScheduleHomeCard extends StatefulWidget {
  const ScheduleHomeCard({super.key});

  @override
  State<ScheduleHomeCard> createState() => _ScheduleHomeCardState();
}

class _ScheduleHomeCardState extends State<ScheduleHomeCard> {
  ReadingSchedule? _s;
  Set<int> _read = {};
  bool _loaded = false;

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
    if (mounted) {
      setState(() {
        _s = s;
        _read = read;
        _loaded = true;
      });
    }
  }

  void _open() => Navigator.of(context).pushNamed(Routes.readingSchedule);

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final s = _s;
    if (s == null) return _invite();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final t = s.indexOf(today);
    final all = s.chapters;
    final readCount = all.where((c) => _read.contains(c.key)).length;
    final progress = all.isEmpty ? 0.0 : readCount / all.length;
    final behind = s.behind(_read, today);
    final active = t >= 0 && t < s.dayCount;
    final doneToday = active && s.isDone(t, _read);

    final String title;
    final String line;
    if (readCount == all.length) {
      title = 'خلّصت الجدول 🎉';
      line = s.title;
    } else if (!active) {
      title = t < 0 ? 'جدولك بيبدأ قريب' : 'كمّل اللي فاضل';
      line = s.title;
    } else {
      title = doneToday ? 'خلّصت نصيب النهارده' : 'نصيب النهارده';
      line = ReadingSchedule.label(s.days[t]);
    }

    return QCard(
      onTap: _open,
      padding: const EdgeInsets.all(14),
      borderColor: doneToday ? QC.greenBorder : QC.border,
      child: Row(
        children: [
          ProgressRing(
            value: progress,
            size: 58,
            stroke: 6,
            color: doneToday ? QC.green : QC.gold,
            track: QC.tan,
            center: doneToday
                ? QIcon(iCheck, size: 22, color: QC.green)
                : Text(
                    '${arDigits((progress * 100).round())}٪',
                    style: QT.plex(13, w: FontWeight.w800, c: QC.brown),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: QT.kufi(15.5, w: FontWeight.w800),
                      ),
                    ),
                    if (active) ...[
                      const SizedBox(width: 8),
                      Text(
                        'يوم ${arDigits(t + 1)}/${arDigits(s.dayCount)}',
                        style: QT.plex(12, c: QC.muted),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: QT.plex(13.5, c: doneToday ? QC.muted : QC.text),
                ),
                if (behind > 0) ...[
                  const SizedBox(height: 6),
                  QPill(
                    'متأخر ${daysPhrase(behind)}',
                    bg: QC.roseSoft,
                    fg: QC.red,
                    fontSize: 11.5,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          QIcon(QI.chevron, size: 18, color: QC.muted),
        ],
      ),
    );
  }

  Widget _invite() => QCard(
    onTap: _open,
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        QIconBox(
          icon: iCalendar,
          size: 48,
          iconSize: 24,
          bg: QC.goldSoft,
          fg: QC.brown,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('جدول قرايتي', style: QT.kufi(15.5, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                'اختار تقرا إيه وفي قد إيه، ونفكّرك كل يوم',
                style: QT.plex(13, c: QC.muted),
              ),
            ],
          ),
        ),
        QPill(
          'ابدأ',
          bg: QC.brown,
          fg: QC.white,
          fontSize: 13,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        ),
      ],
    ),
  );
}
