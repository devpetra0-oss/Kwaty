// Shared pieces for the hymn-meeting (QR) flow:
// Meetings → MeetingDetails → HymnPicker/HymnSearch → MeetingNew → MeetingQR
// and the attendee side: MeetingJoin → HymnView.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../data/services/hymn_db.dart';
import '../../../data/services/meeting_live.dart';
import '../../../data/services/meeting_store.dart';
import '../../design/q_kit.dart';

// Extra colors used only by the meeting screens (from the design HTML).
class MC {
  MC._();
  static Color get track =>
      QC.adapt(const Color(0xFFEFE5D6)); // tab track, "خلص" pill, progress
  static const greenOnText = Color(0xFFE6EFD6);
  static Color get selectedRow => QC.adapt(const Color(0xFFF6EAE4));
  static Color get deleteBg => QC.adapt(const Color(0xFFF6E1DA));
  static const deleteFg = Color(0xFFA33A22);
  static Color get hint => QC.adapt(const Color(0xFF9A8576));
  static const toastText = Color(0xFFF6E6D8);
  static const blue = Color(0xFF3E6E8E);
  static const purple = Color(0xFF7A4A8C);
}

// Icons copied from the design markup.
class MI {
  MI._();
  static const plus = '<path d="M12 5v14M5 12h14"/>';
  static const people =
      '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>';
  static const scan =
      '<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16"/>';
  static const qr =
      '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM18 18h3v3h-3zM14 20h2M20 14v2"/>';
  static const check = '<path d="M5 12l5 5 9-10"/>';
  static const calendar =
      '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';
  static const clock = '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>';
  static const pin =
      '<path d="M12 21s-7-6.2-7-11a7 7 0 0 1 14 0c0 4.8-7 11-7 11z"/><circle cx="12" cy="10" r="2.5"/>';
  static const pencil = '<path d="M4 20h4L19 9l-4-4L4 16z"/>';
  static const grip =
      '<circle cx="9" cy="6" r="1"/><circle cx="15" cy="6" r="1"/><circle cx="9" cy="12" r="1"/><circle cx="15" cy="12" r="1"/><circle cx="9" cy="18" r="1"/><circle cx="15" cy="18" r="1"/>';
  static const trash =
      '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>';
  static const search =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>';
  static const info =
      '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5h.01"/>';
  static const close = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const download = '<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>';
  static const screen =
      '<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/>';
  static const repeat =
      '<path d="M17 2l3 3-3 3"/><path d="M4 11V9a4 4 0 0 1 4-4h12"/><path d="M7 22l-3-3 3-3"/><path d="M20 13v2a4 4 0 0 1-4 4H4"/>';
}

/// Western → Arabic-Indic digits.
String ar(Object n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => d[int.parse(m[0]!)],
  );
}

/// "٣ ترانيم" / "ترنيمة واحدة" …
String hymnsCount(int n) {
  if (n == 0) return 'مفيش ترانيم';
  if (n == 1) return 'ترنيمة واحدة';
  if (n == 2) return 'ترنيمتين';
  if (n <= 10) return '${ar(n)} ترانيم';
  return '${ar(n)} ترنيمة';
}

// ─────────────────────────── Dates ───────────────────────────
const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// "الجمعة ٢٠ نوفمبر"
String meetingDateText(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${ar(d.day)} ${_months[d.month - 1]}';

/// "٧:٠٠ م"
String meetingTimeText(int minutes) {
  final h24 = minutes ~/ 60, m = minutes % 60;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  return '${ar(h)}:${ar(m.toString().padLeft(2, '0'))} ${h24 < 12 ? 'ص' : 'م'}';
}

Color meetingColor(Meeting m) =>
    MeetingDraft.colors[m.color.clamp(0, MeetingDraft.colors.length - 1)];

// ─────────────────────────── Draft state ───────────────────────────
/// The meeting being created or edited; shared by the flow screens
/// (details → hymns → order → QR). [save] stores it on the phone and, when
/// there's internet, on the server too (for the join code and live hymn).
class MeetingDraft extends ChangeNotifier {
  MeetingDraft._();
  static final MeetingDraft instance = MeetingDraft._();

  static const types = [
    'اجتماع شباب',
    'اجتماع خدام',
    'مدارس أحد',
    'تسبحة',
    'رحلة أو مؤتمر',
    'أخرى',
  ];
  static List<Color> get colors => [
    QC.brown,
    QC.green,
    QC.amber,
    MC.blue,
    MC.purple,
  ];

  /// The saved meeting this draft edits (null for a new one).
  Meeting? editing;

  String name = '';
  int typeIndex = 0;
  DateTime date = DateTime.now();
  TimeOfDay time = const TimeOfDay(hour: 19, minute: 0);
  String place = '';
  String notes = '';
  int colorIndex = 0;
  bool hostControls = true;

  /// Ordered hymns of the meeting.
  final List<Hymn> hymns = [];

  /// Hymns added after the list was first arranged ("جديدة" badge).
  final Set<int> fresh = {};
  bool addingMore = false;

  Color get color => colors[colorIndex];
  String get typeName => types[typeIndex];
  String get dateText => meetingDateText(date);
  String get timeText => meetingTimeText(time.hour * 60 + time.minute);

  /// Empty draft for «اجتماع جديد».
  void startNew() {
    final now = DateTime.now();
    editing = null;
    name = '';
    typeIndex = 0;
    date = DateTime(now.year, now.month, now.day);
    time = const TimeOfDay(hour: 19, minute: 0);
    place = '';
    notes = '';
    colorIndex = 0;
    hostControls = true;
    hymns.clear();
    fresh.clear();
    addingMore = false;
    notifyListeners();
  }

  /// Draft from a saved meeting (to change its details or hymns).
  Future<void> load(Meeting m) async {
    editing = m;
    name = m.name;
    typeIndex = m.type.clamp(0, types.length - 1);
    date = m.date;
    time = TimeOfDay(hour: m.minutes ~/ 60, minute: m.minutes % 60);
    place = m.place;
    notes = m.notes;
    colorIndex = m.color.clamp(0, colors.length - 1);
    hostControls = m.hostControls;
    hymns
      ..clear()
      ..addAll(await HymnDb.byIds(m.hymns));
    fresh.clear();
    addingMore = true;
    notifyListeners();
  }

  /// Stores the draft; returns the saved meeting at once and puts it on the
  /// server in the background ([MeetingsDb.changes] fires when the code
  /// arrives).
  Future<Meeting> save() async {
    final m = editing?.copy() ?? Meeting(name: name, date: date);
    m
      ..name = name
      ..type = typeIndex
      ..date = DateTime(date.year, date.month, date.day)
      ..minutes = time.hour * 60 + time.minute
      ..place = place
      ..notes = notes
      ..color = colorIndex
      ..hostControls = hostControls
      ..hymns = [for (final h in hymns) h.id]
      ..mine = true
      ..needsPublish = true;
    if (m.current >= m.hymns.length) m.current = 0;
    await MeetingsDb.save(m);
    editing = m;
    unawaited(MeetingLive.publish(m.copy()));
    return m;
  }

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  int? numberOf(Hymn h) {
    final i = hymns.indexOf(h);
    return i < 0 ? null : i + 1;
  }

  void toggle(Hymn h) {
    if (hymns.remove(h)) {
      fresh.remove(h.id);
    } else {
      hymns.add(h);
      if (addingMore) fresh.add(h.id);
    }
    notifyListeners();
  }

  void clear() {
    hymns.clear();
    fresh.clear();
    notifyListeners();
  }

  int removeAt(int i) {
    fresh.remove(hymns.removeAt(i).id);
    notifyListeners();
    return i;
  }

  void insert(int i, Hymn h) {
    hymns.insert(i.clamp(0, hymns.length), h);
    notifyListeners();
  }

  void reorder(int from, int to) {
    if (to > from) to -= 1;
    final h = hymns.removeAt(from);
    hymns.insert(to, h);
    notifyListeners();
  }
}

// ─────────────────────────── Widgets ───────────────────────────
/// "١ التفاصيل —— ٢ الترانيم —— ٣ المشاركة" (current = 1-based).
class StepBar extends StatelessWidget {
  final int current;
  const StepBar({super.key, required this.current});

  static const _labels = ['التفاصيل', 'الترانيم', 'المشاركة'];

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final step = i + 1;
      final done = step < current;
      final active = step == current;
      if (i > 0) {
        children.add(const SizedBox(width: 8));
        children.add(
          Expanded(
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: step <= current ? QC.green : QC.border,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        );
        children.add(const SizedBox(width: 8));
      }
      children.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: done ? QC.green : (active ? QC.brown : QC.surface),
                shape: BoxShape.circle,
                border: done || active
                    ? null
                    : Border.all(color: QC.border, width: 1.5),
              ),
              alignment: Alignment.center,
              child: done
                  ? const QIcon(MI.check, size: 14, color: QC.white, stroke: 3)
                  : Text(
                      ar(step),
                      style: QT.plex(
                        12,
                        w: FontWeight.w800,
                        c: active ? QC.white : QC.muted,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Text(
              _labels[i],
              style: QT.plex(
                13,
                w: active ? FontWeight.w700 : FontWeight.w500,
                c: active ? QC.text : QC.muted,
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      label: 'خطوة ${ar(current)} من ٣',
      child: Row(children: children),
    );
  }
}

/// Cross bullet + title used for "اجتماعاتي", "الترتيب", …
class MSectionTitle extends StatelessWidget {
  final String title;
  final Widget? suffix;
  const MSectionTitle(this.title, {super.key, this.suffix});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const QCross(size: 14),
      const SizedBox(width: 8),
      Text(title, style: QT.kufi(16)),
      if (suffix != null) ...[const SizedBox(width: 6), suffix!],
    ],
  );
}

/// Fixed bottom action area with the upward shadow.
class MBottomBar extends StatelessWidget {
  final Widget child;
  final bool rounded;
  final double top;
  final double shadowAlpha;
  const MBottomBar({
    super.key,
    required this.child,
    this.rounded = false,
    this.top = 12,
    this.shadowAlpha = 0.08,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(
      20,
      top,
      20,
      28 + MediaQuery.of(context).padding.bottom * 0.5,
    ),
    decoration: BoxDecoration(
      color: QC.bg,
      borderRadius: rounded
          ? const BorderRadius.vertical(top: Radius.circular(24))
          : null,
      boxShadow: [
        BoxShadow(
          color: QC.text.withValues(alpha: shadowAlpha),
          blurRadius: 20,
          offset: const Offset(0, -8),
        ),
      ],
    ),
    child: child,
  );
}

/// 54px brown CTA with trailing icon ("التالي: …").
class MNextButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final String icon;
  final bool iconFirst;
  const MNextButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon = QI.chevron,
    this.iconFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    final ic = QIcon(
      icon,
      size: 20,
      color: QC.white,
      stroke: iconFirst ? 2 : 2.2,
    );
    final tx = Flexible(
      child: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: QT.kufi(17, c: QC.white),
      ),
    );
    return QTap(
      onTap: onTap,
      radius: 16,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: onTap == null ? QC.brown.withValues(alpha: 0.5) : QC.brown,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: iconFirst
              ? [ic, const SizedBox(width: 10), tx]
              : [tx, const SizedBox(width: 10), ic],
        ),
      ),
    );
  }
}

/// Selectable hymn row (picker & search). [number] = 1-based position when selected.
class HymnSelectRow extends StatelessWidget {
  final String title;
  final int? number;
  final VoidCallback onTap;
  final String? highlight;
  const HymnSelectRow({
    super.key,
    required this.title,
    required this.number,
    required this.onTap,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final selected = number != null;
    final base = QT.plex(15, w: selected ? FontWeight.w700 : FontWeight.w500);
    return Semantics(
      button: true,
      selected: selected,
      child: QTap(
        onTap: onTap,
        radius: 14,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? MC.selectedRow : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? QC.brown : null,
                  borderRadius: BorderRadius.circular(10),
                  border: selected
                      ? null
                      : Border.all(color: QC.dashed, width: 2),
                ),
                alignment: Alignment.center,
                child: selected
                    ? Text(
                        ar(number!),
                        style: QT.kufi(15, w: FontWeight.w800, c: QC.white),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(child: _title(base)),
              const SizedBox(width: 12),
              QIcon(QI.music, size: 18, color: QC.dashedText),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(TextStyle base) {
    final q = highlight?.trim() ?? '';
    final i = q.isEmpty ? -1 : title.indexOf(q);
    if (i < 0) return Text(title, style: base);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          if (i > 0) TextSpan(text: title.substring(0, i)),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: QC.peach,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                title.substring(i, i + q.length),
                style: base.copyWith(
                  color: QC.brown,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          TextSpan(text: title.substring(i + q.length)),
        ],
      ),
    );
  }
}

/// White rounded list container holding [HymnSelectRow]s.
class HymnListBox extends StatelessWidget {
  final List<Widget> children;
  const HymnListBox({super.key, required this.children});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 2),
          children[i],
        ],
      ],
    ),
  );
}

/// Info hint line with the (i) icon.
class MHint extends StatelessWidget {
  final String text;
  const MHint(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(top: 2),
        child: QIcon(MI.info, size: 16, color: QC.muted),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(text, style: QT.plex(12.5, c: QC.muted)),
      ),
    ],
  );
}

/// Bottom bar of picker/search: "اخترت ٣ ترانيم · مسح الكل", chips, next.
class SelectionBar extends StatelessWidget {
  final VoidCallback onNext;
  const SelectionBar({super.key, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final d = MeetingDraft.instance;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => MBottomBar(
        rounded: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    d.hymns.isEmpty
                        ? 'لسه ما اخترتش ترانيم'
                        : 'اخترت ${hymnsCount(d.hymns.length)}',
                    style: QT.kufi(15, w: FontWeight.w800),
                  ),
                ),
                if (d.hymns.isNotEmpty)
                  GestureDetector(
                    onTap: d.clear,
                    child: Text(
                      'مسح الكل',
                      style: QT.plex(13, w: FontWeight.w600, c: QC.brown),
                    ),
                  ),
              ],
            ),
            if (d.hymns.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: d.hymns.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => _chip(i, d.hymns[i]),
                ),
              ),
            ],
            const SizedBox(height: 10),
            MNextButton(
              label: 'التالي: رتّب الترانيم',
              onTap: d.hymns.isEmpty ? null : onNext,
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(int i, Hymn h) => Container(
    height: 34,
    padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: QC.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: QC.brown, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            ar(i + 1),
            style: QT.plex(11, w: FontWeight.w800, c: QC.white),
          ),
        ),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 74),
          child: Text(
            h.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: QT.plex(13, w: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: 'شيل',
          child: GestureDetector(
            onTap: () => MeetingDraft.instance.toggle(h),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 22,
              height: 22,
              child: Center(
                child: QIcon(MI.close, size: 14, color: QC.muted, stroke: 2.2),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Faint white cross watermark used on the colored hero cards.
class MWatermark extends StatelessWidget {
  final double size;
  final double offset;
  final double opacity;
  const MWatermark({
    super.key,
    this.size = 100,
    this.offset = -16,
    this.opacity = 0.08,
  });
  @override
  Widget build(BuildContext context) => PositionedDirectional(
    end: offset,
    top: offset,
    child: QCross(size: size, color: QC.white, opacity: opacity),
  );
}

// ─────────────────────────── QR ───────────────────────────
/// The meeting's QR: plain JSON (see [MeetingShare]) so it can be read
/// without internet.
class MeetingQrCode extends StatelessWidget {
  final String data;
  final double size;
  const MeetingQrCode({super.key, required this.data, this.size = 196});

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'QR كود الاجتماع',
    child: SizedBox(
      width: size,
      height: size,
      child: QrImageView(
        data: data,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: QC.text),
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: QC.text,
        ),
        errorStateBuilder: (_, _) => Center(
          child: Text(
            'الاجتماع كبير على QR واحد،\nقلّل الترانيم أو الملاحظات',
            textAlign: TextAlign.center,
            style: QT.plex(13, c: QC.muted),
          ),
        ),
      ),
    ),
  );
}

/// Lazy version of [HymnListBox] for long lists (1,972 hymns): the same
/// white rounded box, built row by row as it scrolls.
class SliverHymnListBox extends StatelessWidget {
  final int count;
  final Widget Function(BuildContext context, int i) builder;
  const SliverHymnListBox({
    super.key,
    required this.count,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) => DecoratedSliver(
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    sliver: SliverPadding(
      padding: const EdgeInsets.all(4),
      sliver: SliverList.separated(
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: 2),
        itemBuilder: builder,
      ),
    ),
  );
}
