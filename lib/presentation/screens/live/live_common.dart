// Shared pieces for the live-streaming screens (LiveHub, LivePlayer,
// LiveFullscreen, LiveRecording, LiveSchedule, LiveReminder).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/q_kit.dart';

// ─────────────────────────── Icons (from the design) ───────────────────────────
class LiveIcons {
  LiveIcons._();
  static const playFill = '<path d="M8 5l11 7-11 7z" fill="#FFFFFF"/>';
  static const pauseFill =
      '<rect x="6" y="5" width="4" height="14" rx="1" fill="#FFFFFF"/><rect x="14" y="5" width="4" height="14" rx="1" fill="#FFFFFF"/>';
  static const expand = '<path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/>';
  static const collapse = '<path d="M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5"/>';
  static const headphones =
      '<path d="M4 15v-3a8 8 0 0 1 16 0v3"/><rect x="3" y="14" width="5" height="7" rx="2"/><rect x="16" y="14" width="5" height="7" rx="2"/>';
  static const volume =
      '<path d="M4 9v6h4l5 4V5L8 9z"/><path d="M16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11"/>';
  static const volumeOff =
      '<path d="M4 9v6h4l5 4V5L8 9z"/><path d="M16 9l5 6M21 9l-5 6"/>';
  static const check = '<path d="M5 12l5 5 9-10"/>';
  static const download = '<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>';
  static const clock = '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>';
  static const repeat =
      '<path d="M17 2l3 3-3 3"/><path d="M4 11V9a4 4 0 0 1 4-4h12"/><path d="M7 22l-3-3 3-3"/><path d="M20 13v2a4 4 0 0 1-4 4H4"/>';
  static const calendar =
      '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';
  static const close = '<path d="M6 6l12 12M18 6L6 18"/>';
}

// ─────────────────────────── Helpers ───────────────────────────
String arNum(Object n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : d[i];
  }).join();
}

/// "٦:٠٠ م"
String arTime(int minutesOfDay) {
  final m = ((minutesOfDay % 1440) + 1440) % 1440;
  final h = m ~/ 60, mm = m % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '${arNum(h12)}:${arNum(mm.toString().padLeft(2, '0'))} ${h < 12 ? 'ص' : 'م'}';
}

// ─────────────────────────── Schedule data ───────────────────────────
class LiveDay {
  final String short; // اتنين
  final String long; // الاتنين
  final int date; // 16
  const LiveDay(this.short, this.long, this.date);
}

/// Week shown in the schedule (design: ١٦ → ٢٢ نوفمبر). Index 0 = today.
/// TODO(api): replace with Endpoints.liveSchedule response.
const liveWeek = [
  LiveDay('اتنين', 'الاتنين', 16),
  LiveDay('تلات', 'التلات', 17),
  LiveDay('أربع', 'الأربعاء', 18),
  LiveDay('خميس', 'الخميس', 19),
  LiveDay('جمعة', 'الجمعة', 20),
  LiveDay('سبت', 'السبت', 21),
  LiveDay('حد', 'الأحد', 22),
];
const liveMonth = 'نوفمبر';

enum LiveCategory { liturgy, vespers, meeting }

class LiveEvent {
  final String id;
  final String title;
  final int day; // index into [liveWeek]
  final int start; // minutes of day
  final String duration;
  final Color accent;
  final LiveCategory category;
  const LiveEvent(
    this.id,
    this.title,
    this.day,
    this.start,
    this.duration,
    this.accent,
    this.category,
  );

  LiveDay get weekday => liveWeek[day];
  String get time => arTime(start);
}

List<LiveEvent> get liveEvents => [
  LiveEvent(
    'vespers-16',
    'عشية',
    0,
    18 * 60,
    'ساعة و١٠ دقايق',
    QC.brown,
    LiveCategory.vespers,
  ),
  LiveEvent(
    'liturgy-18',
    'قداس الأربعاء',
    2,
    7 * 60,
    'ساعتين',
    QC.brown,
    LiveCategory.liturgy,
  ),
  LiveEvent(
    'servants-18',
    'اجتماع الخدام',
    2,
    20 * 60,
    'ساعة',
    QC.green,
    LiveCategory.meeting,
  ),
  LiveEvent(
    'youth-20',
    'اجتماع الشباب',
    4,
    19 * 60,
    'ساعة ونص',
    QC.green,
    LiveCategory.meeting,
  ),
  LiveEvent(
    'vespers-21',
    'عشية الأحد',
    5,
    18 * 60,
    'ساعة و١٠ دقايق',
    QC.gold,
    LiveCategory.vespers,
  ),
  LiveEvent(
    'liturgy-22',
    'قداس الأحد',
    6,
    8 * 60,
    'ساعتين و١٠ دقايق',
    QC.brown,
    LiveCategory.liturgy,
  ),
];

LiveEvent liveEventById(String id) =>
    liveEvents.firstWhere((e) => e.id == id, orElse: () => liveEvents.last);

// ─────────────────────────── Reminders store ───────────────────────────
/// Offsets (minutes before start) in the order of the "فكّرني إمتى؟" grid.
const reminderOffsets = [0, 15, 60, 1440];
const reminderOffsetLabels = [
  'وقت ما يبدأ',
  'قبلها بـ ١٥ دقيقة',
  'قبلها بساعة',
  'قبلها بيوم',
];

String reminderNote(int offset) =>
    'هنفكّرك ${offset == 0 ? 'وقت ما يبدأ' : reminderOffsetLabels[reminderOffsets.indexOf(offset).clamp(0, 3)]}';

class LiveReminder {
  bool on;
  int offset;
  bool repeat;
  bool calendar;
  LiveReminder({
    this.on = false,
    this.offset = 60,
    this.repeat = false,
    this.calendar = false,
  });

  LiveReminder copy() =>
      LiveReminder(on: on, offset: offset, repeat: repeat, calendar: calendar);
  Map<String, dynamic> toJson() => {
    'on': on,
    'offset': offset,
    'repeat': repeat,
    'calendar': calendar,
  };
  factory LiveReminder.fromJson(Map<String, dynamic> j) => LiveReminder(
    on: j['on'] == true,
    offset: (j['offset'] as num?)?.toInt() ?? 60,
    repeat: j['repeat'] == true,
    calendar: j['calendar'] == true,
  );
}

/// Persists reminder toggles in shared_preferences.
/// TODO(notifications): schedule/cancel a local notification when a reminder
/// is saved (needs flutter_local_notifications + timezone) and push the
/// subscription to the backend (Endpoints.notificationSettings).
class LiveReminderStore extends ChangeNotifier {
  LiveReminderStore._() {
    _load();
  }
  static final instance = LiveReminderStore._();
  static const _key = 'live_reminders_v1';
  static const _autoKey = 'live_auto_sunday_v1';

  final Map<String, LiveReminder> _items = {
    // Design defaults: two reminders on.
    'youth-20': LiveReminder(on: true, offset: 60),
    'liturgy-22': LiveReminder(on: true, offset: 60, repeat: true),
  };
  bool _autoSunday = true;

  bool get autoSunday => _autoSunday;
  LiveReminder of(String id) => _items[id] ?? LiveReminder();
  int get activeCount => _items.values.where((r) => r.on).length;

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _items
          ..clear()
          ..addAll(
            m.map(
              (k, v) =>
                  MapEntry(k, LiveReminder.fromJson(v as Map<String, dynamic>)),
            ),
          );
      }
      _autoSunday = p.getBool(_autoKey) ?? _autoSunday;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _key,
        jsonEncode(_items.map((k, v) => MapEntry(k, v.toJson()))),
      );
      await p.setBool(_autoKey, _autoSunday);
    } catch (_) {}
  }

  void put(String id, LiveReminder r) {
    _items[id] = r;
    notifyListeners();
    _save();
  }

  void toggle(String id) {
    final r = of(id).copy()..on = !of(id).on;
    put(id, r);
  }

  void setAutoSunday(bool v) {
    _autoSunday = v;
    notifyListeners();
    _save();
  }
}

// ─────────────────────────── Widgets ───────────────────────────
/// Red "مباشر" pill with a white dot.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: QC.red,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: QC.surface,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          'مباشر',
          style: QT.plex(12, w: FontWeight.w800, c: QC.white),
        ),
      ],
    ),
  );
}

/// Video poster: radial maroon gradient, faint white cross, bottom shade.
/// TODO(video): when wiring playback, put a `VideoPlayer(controller)` (from
/// the existing video_player dependency) as the first child of this stack,
/// initialised with the URL from ApiService.getLiveStreamUrl().
class LivePoster extends StatelessWidget {
  final double height;
  final double radius;
  final double crossSize;
  final List<Widget> overlay;
  final double? width;
  const LivePoster({
    super.key,
    required this.height,
    this.radius = 0,
    required this.crossSize,
    this.overlay = const [],
    this.width,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(
      height: height,
      width: width ?? double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.4),
                radius: 1.15,
                colors: [QC.brown, QC.brownDeep, Color(0xFF1E0A05)],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          Center(
            child: QCross(size: crossSize, color: QC.white, opacity: 0.07),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: 0.4,
              widthFactor: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x73000000)],
                  ),
                ),
              ),
            ),
          ),
          ...overlay,
        ],
      ),
    ),
  );
}

/// Translucent round play/pause button centred on posters.
class LiveRoundButton extends StatelessWidget {
  final double size;
  final double iconSize;
  final bool playing;
  final VoidCallback? onTap;
  const LiveRoundButton({
    super.key,
    required this.size,
    required this.iconSize,
    this.playing = false,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: playing ? 'إيقاف مؤقت' : 'تشغيل',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Color(0x2EFFFFFF),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: QIcon(
          playing ? LiveIcons.pauseFill : LiveIcons.playFill,
          size: iconSize,
          color: QC.white,
          stroke: 0,
        ),
      ),
    ),
  );
}

/// Small dark chip with duration (LTR) e.g. 2:05:00.
class LiveDurationChip extends StatelessWidget {
  final String text;
  const LiveDurationChip(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0x73000000),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      textDirection: TextDirection.ltr,
      style: QT.plex(12, w: FontWeight.w700, c: QC.white),
    ),
  );
}

/// 62px outlined action tile (icon over label) used under players.
class LiveActionTile extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  const LiveActionTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.active = false,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: QTap(
      onTap: onTap,
      radius: 16,
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: active ? QC.tan : QC.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? QC.brown : QC.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            QIcon(icon, size: 20, color: active ? QC.brown : QC.text),
            const SizedBox(height: 4),
            Text(
              label,
              style: QT.plex(
                12,
                w: FontWeight.w600,
                c: active ? QC.brown : QC.text,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 48×28 switch (green on, #D9CCBA off).
class LiveSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  const LiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    label: label,
    child: GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 48,
        height: 28,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? QC.green : const Color(0xFFD9CCBA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 160),
          // RTL: "flex-end" = left.
          alignment: value
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: QC.surface,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
