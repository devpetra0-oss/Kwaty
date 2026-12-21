// LiveReminder.dc.html — تفعيل التذكير
// A bottom sheet over the (blurred) schedule. Used two ways:
//  • showLiveReminderSheet(context, event) from the schedule bells, and
//  • LiveReminderScreen as a standalone route (Routes.liveReminder).
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../design/q_kit.dart';
import 'live_common.dart';
import 'live_schedule_screen.dart';

const _scrim = Color(0x802B1712); // rgba(43,23,18,0.5)

Future<void> showLiveReminderSheet(BuildContext context, LiveEvent event) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: _scrim,
      builder: (_) => LiveReminderSheet(event: event),
    );

class LiveReminderScreen extends StatelessWidget {
  final String eventId;
  const LiveReminderScreen({super.key, this.eventId = 'liturgy-22'});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Schedule behind, blurred 1px like the design.
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
          child: const IgnorePointer(child: LiveScheduleScreen()),
        ),
        Positioned.fill(
          child: Semantics(
            button: true,
            label: 'قفل',
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: const ColoredBox(color: _scrim),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            type: MaterialType.transparency,
            child: LiveReminderSheet(event: liveEventById(eventId)),
          ),
        ),
      ],
    );
  }
}

class LiveReminderSheet extends StatefulWidget {
  final LiveEvent event;
  const LiveReminderSheet({super.key, required this.event});

  @override
  State<LiveReminderSheet> createState() => _LiveReminderSheetState();
}

class _LiveReminderSheetState extends State<LiveReminderSheet> {
  late LiveReminder _r;

  @override
  void initState() {
    super.initState();
    _r = LiveReminderStore.instance.of(widget.event.id).copy();
    // Opening the sheet from a bell means "I want a reminder".
    if (!_r.on) _r.on = true;
  }

  LiveEvent get e => widget.event;

  String get _notifyText {
    if (!_r.on) return 'مش مفعّل';
    if (_r.offset >= 1440) {
      return 'مفعّل · هيجيلك إشعار قبلها بيوم ${arTime(e.start)}';
    }
    return 'مفعّل · هيجيلك إشعار ${arTime(e.start - _r.offset)}';
  }

  void _save() {
    LiveReminderStore.instance.put(e.id, _r);
    qToast(context, _r.on ? 'اتحفظ التذكير' : 'اتلغى التذكير');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: QC.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 26 + bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9CCBA),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _head(),
              const SizedBox(height: 16),
              _enableCard(),
              const SizedBox(height: 16),
              _offsets(),
              const SizedBox(height: 16),
              _settings(),
              const SizedBox(height: 16),
              QButton(
                label: 'حفظ التذكير',
                leadingIcon: LiveIcons.check,
                height: 54,
                fontSize: 16,
                onTap: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head() => Row(
    children: [
      QIconBox(
        icon: QI.church,
        size: 52,
        iconSize: 26,
        radius: 16,
        bg: QC.brown,
        fg: QC.white,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.title, style: QT.kufi(18, w: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(
              '${e.weekday.long} ${arNum(e.weekday.date)} $liveMonth · ${e.time} · مباشر',
              style: QT.plex(12.5, c: QC.muted),
            ),
          ],
        ),
      ),
      Semantics(
        button: true,
        label: 'قفل',
        child: QTap(
          radius: 12,
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: QC.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: QC.border),
            ),
            alignment: Alignment.center,
            child: QIcon(LiveIcons.close, size: 18, color: QC.text),
          ),
        ),
      ),
    ],
  );

  Widget _enableCard() => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: _r.on ? QC.green : QC.border,
        width: _r.on ? 1.5 : 1,
      ),
    ),
    child: Row(
      children: [
        QIconBox(
          icon: QI.bell,
          size: 40,
          iconSize: 21,
          radius: 12,
          bg: _r.on ? QC.greenSoft : QC.tan,
          fg: _r.on ? QC.green : QC.muted,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('فعّل التذكير', style: QT.kufi(15)),
              const SizedBox(height: 2),
              Text(
                _notifyText,
                style: QT.plex(
                  12,
                  w: FontWeight.w600,
                  c: _r.on ? QC.green : QC.muted,
                ),
              ),
            ],
          ),
        ),
        LiveSwitch(
          value: _r.on,
          label: 'فعّل التذكير',
          onChanged: (v) => setState(() => _r.on = v),
        ),
      ],
    ),
  );

  Widget _offsets() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'فكّرني إمتى؟',
        style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
      ),
      const SizedBox(height: 10),
      for (var row = 0; row < 2; row++) ...[
        if (row > 0) const SizedBox(height: 8),
        Row(
          children: [
            for (var col = 0; col < 2; col++) ...[
              if (col > 0) const SizedBox(width: 8),
              Expanded(child: _offsetButton(row * 2 + col)),
            ],
          ],
        ),
      ],
    ],
  );

  Widget _offsetButton(int i) {
    final sel = _r.offset == reminderOffsets[i];
    return Semantics(
      button: true,
      selected: sel,
      child: QTap(
        radius: 12,
        onTap: () => setState(() {
          _r.offset = reminderOffsets[i];
          _r.on = true;
        }),
        child: Container(
          height: 42,
          decoration: BoxDecoration(
            color: sel ? QC.adapt(const Color(0xFFF6E9E2)) : QC.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? QC.brown : QC.border, width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (sel) ...[
                QIcon(LiveIcons.check, size: 14, color: QC.brown, stroke: 3),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  reminderOffsetLabels[i],
                  overflow: TextOverflow.ellipsis,
                  style: QT.plex(
                    13.5,
                    w: FontWeight.w700,
                    c: sel ? QC.brown : QC.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _settingRow(
    String icon,
    String title,
    String sub,
    Widget trailing, {
    bool divider = true,
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: QC.border)) : null,
      ),
      child: Row(
        children: [
          QIconBox(icon: icon, size: 38, iconSize: 19, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: QT.plex(14.5, w: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(sub, style: QT.plex(12, c: QC.muted)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    ),
  );

  Widget _settings() => QCard(
    radius: 18,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        _settingRow(
          LiveIcons.repeat,
          'كرّر كل أسبوع',
          'كل ${e.weekday.short} الساعة ${e.time}',
          LiveSwitch(
            value: _r.repeat,
            label: 'كرّر كل أسبوع',
            onChanged: (v) => setState(() => _r.repeat = v),
          ),
        ),
        _settingRow(
          LiveIcons.volume,
          'صوت التنبيه',
          'ناقوس الكنيسة',
          QIcon(QI.chevron, size: 18, color: QC.muted),
          // TODO(notifications): sound picker once local notifications exist.
          onTap: () => qToast(context, 'اختيار الصوت هيتفعّل قريب'),
        ),
        _settingRow(
          LiveIcons.calendar,
          'ضيفه للتقويم',
          'يتسجّل في تقويم الموبايل',
          LiveSwitch(
            value: _r.calendar,
            label: 'ضيفه للتقويم',
            onChanged: (v) => setState(() => _r.calendar = v),
          ),
          divider: false,
        ),
      ],
    ),
  );
}
