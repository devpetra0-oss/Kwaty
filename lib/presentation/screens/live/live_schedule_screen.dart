// LiveSchedule.dc.html — مواعيد البث
import 'package:flutter/material.dart';

import '../../design/q_kit.dart';
import 'live_common.dart';
import 'live_reminder_screen.dart';

class LiveScheduleScreen extends StatefulWidget {
  const LiveScheduleScreen({super.key});

  @override
  State<LiveScheduleScreen> createState() => _LiveScheduleScreenState();
}

class _LiveScheduleScreenState extends State<LiveScheduleScreen> {
  int _day = 0; // index into liveWeek; 0 = today
  int _filter = 0;
  final _sectionKeys = List.generate(liveWeek.length, (_) => GlobalKey());

  static const _filters = ['الكل', 'قداسات', 'عشيات', 'اجتماعات'];
  static const _filterCats = [
    null,
    LiveCategory.liturgy,
    LiveCategory.vespers,
    LiveCategory.meeting,
  ];

  List<LiveEvent> _eventsFor(int day) => liveEvents
      .where(
        (e) =>
            e.day == day &&
            (_filterCats[_filter] == null ||
                e.category == _filterCats[_filter]),
      )
      .toList();

  void _selectDay(int i) {
    setState(() => _day = i);
    final ctx = _sectionKeys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.05,
      );
    }
  }

  void _openReminder(LiveEvent e) => showLiveReminderSheet(context, e);

  /// Opens the sheet for the next event that has a reminder (banner tap).
  void _openFirstReminder() {
    final store = LiveReminderStore.instance;
    final e = liveEvents.firstWhere(
      (e) => store.of(e.id).on,
      orElse: () => liveEvents.last,
    );
    _openReminder(e);
  }

  @override
  Widget build(BuildContext context) {
    final store = LiveReminderStore.instance;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'مواعيد البث',
            subtitle:
                'من ${arNum(liveWeek.first.date)} لـ ${arNum(liveWeek.last.date)} $liveMonth',
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _banner(store),
                    const SizedBox(height: 16),
                    LiveDayStrip(selected: _day, onSelect: _selectDay),
                    const SizedBox(height: 16),
                    LiveFilterChips(
                      items: _filters,
                      selected: _filter,
                      onSelect: (i) => setState(() => _filter = i),
                    ),
                    const SizedBox(height: 16),
                    _autoSunday(store),
                    for (var d = 0; d < liveWeek.length; d++)
                      if (_eventsFor(d).isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _section(d, store),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner(LiveReminderStore store) => QTap(
    onTap: _openFirstReminder,
    radius: 20,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: QC.brownDark,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: -30,
            top: -24,
            child: QCross(size: 80, color: QC.white, opacity: 0.08),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: QIcon(QI.bell, size: 22, color: QC.gold, stroke: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.activeCount == 0
                          ? 'مفيش تذكيرات مفعّلة'
                          : 'عندك ${arNum(store.activeCount)} تذكير مفعّلين',
                      style: QT.kufi(15, c: QC.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'دوس على الجرس عشان تفعّل التذكير',
                      style: QT.plex(12, c: const Color(0xBFFFFFFF)),
                    ),
                  ],
                ),
              ),
              const QIcon(QI.chevron, size: 20, color: QC.white, stroke: 2),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _autoSunday(LiveReminderStore store) => QCard(
    radius: 18,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        const QIconBox(
          icon: LiveIcons.repeat,
          size: 40,
          iconSize: 20,
          radius: 12,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'فكّرني بكل قداسات الأحد',
                style: QT.plex(14, w: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text('تذكير تلقائي كل أسبوع', style: QT.plex(12, c: QC.muted)),
            ],
          ),
        ),
        LiveSwitch(
          value: store.autoSunday,
          label: 'تذكير كل قداسات الأحد',
          onChanged: store.setAutoSunday,
        ),
      ],
    ),
  );

  Widget _section(int d, LiveReminderStore store) {
    final day = liveWeek[d];
    final title = d == 0
        ? 'النهاردة · ${day.long} ${arNum(day.date)} $liveMonth'
        : '${day.long} ${arNum(day.date)} $liveMonth';
    return Column(
      key: _sectionKeys[d],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: QT.plex(
            13,
            w: FontWeight.w700,
            c: d == 0 ? QC.brown : QC.muted,
          ),
        ),
        for (final e in _eventsFor(d)) ...[
          const SizedBox(height: 10),
          _eventRow(e, store),
        ],
      ],
    );
  }

  Widget _eventRow(LiveEvent e, LiveReminderStore store) {
    final r = store.of(e.id);
    final parts = e.time.split(' '); // ["٦:٠٠", "م"]
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                children: [
                  Text(parts.first, style: QT.kufi(16, w: FontWeight.w800)),
                  Text(parts.last, style: QT.plex(12, c: QC.muted)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: QC.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: QC.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned(
                    top: 12,
                    bottom: 12,
                    right: 0,
                    child: Container(
                      width: 4,
                      decoration: BoxDecoration(
                        color: e.accent,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 12, 14, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  e.title,
                                  style: QT.plex(15, w: FontWeight.w700),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    QIcon(
                                      LiveIcons.clock,
                                      size: 13,
                                      color: QC.muted,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      e.duration,
                                      style: QT.plex(12, c: QC.muted),
                                    ),
                                  ],
                                ),
                                if (r.on) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    reminderNote(r.offset),
                                    style: QT.plex(
                                      11.5,
                                      w: FontWeight.w700,
                                      c: QC.green,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Semantics(
                          button: true,
                          label: r.on
                              ? 'التذكير مفعّل — ${e.title}'
                              : 'فعّل التذكير — ${e.title}',
                          child: QTap(
                            radius: 14,
                            onTap: () => _openReminder(e),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: r.on ? QC.greenSoft : QC.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: r.on
                                    ? null
                                    : Border.all(color: QC.border, width: 1.5),
                              ),
                              alignment: Alignment.center,
                              child: QIcon(
                                QI.bell,
                                size: 20,
                                color: r.on ? QC.green : QC.muted,
                                stroke: r.on ? 2.2 : 1.8,
                              ),
                            ),
                          ),
                        ),
                      ],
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
}

/// Week strip: 7 day tiles, 66px tall, selected = brown.
class LiveDayStrip extends StatelessWidget {
  final int selected;
  final ValueChanged<int>? onSelect;
  const LiveDayStrip({super.key, required this.selected, this.onSelect});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < liveWeek.length; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(child: _tile(i)),
      ],
    ],
  );

  Widget _tile(int i) {
    final sel = i == selected;
    final hasEvents = liveEvents.any((e) => e.day == i);
    final dot = !hasEvents ? Colors.transparent : (sel ? QC.gold : QC.brown);
    return QTap(
      radius: 16,
      onTap: onSelect == null ? null : () => onSelect!(i),
      child: Container(
        height: 66,
        decoration: BoxDecoration(
          color: sel ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: sel ? QC.brown : QC.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              liveWeek[i].short,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: QT.plex(
                11,
                w: FontWeight.w600,
                c: sel ? const Color(0xCCFFFFFF) : QC.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              arNum(liveWeek[i].date),
              style: QT.kufi(
                17,
                w: FontWeight.w800,
                c: sel ? QC.white : QC.text,
                h: 1.25,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: dot,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Category filter pills (selected = dark #2B1712).
class LiveFilterChips extends StatelessWidget {
  final List<String> items;
  final int selected;
  final ValueChanged<int>? onSelect;
  const LiveFilterChips({
    super.key,
    required this.items,
    required this.selected,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          GestureDetector(
            onTap: onSelect == null ? null : () => onSelect!(i),
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: i == selected ? QC.text : QC.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: i == selected ? QC.text : QC.border),
              ),
              alignment: Alignment.center,
              child: Text(
                items[i],
                style: QT.plex(
                  13,
                  w: FontWeight.w700,
                  c: i == selected ? QC.white : QC.muted,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
