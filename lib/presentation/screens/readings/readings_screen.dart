import 'package:flutter/material.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';

/// Readings.dc.html — القراءات اليومية
class ReadingsScreen extends StatefulWidget {
  const ReadingsScreen({super.key});

  @override
  State<ReadingsScreen> createState() => _ReadingsScreenState();
}

class _Reading {
  final String title;
  final String sub;
  final String? route;
  bool done;
  _Reading(this.title, this.sub, {this.done = false, this.route});
}

class _ReadingsScreenState extends State<ReadingsScreen> {
  static const _calendar =
      '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';
  static const _moon =
      '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>';
  static const _check = '<path d="M5 12l5 5 9-10"/>';
  static const _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  String _ar(int n) =>
      n.toString().split('').map((d) => _arDigits[int.parse(d)]).join();

  static const _days = [
    ('السبت', 14),
    ('الأحد', 15),
    ('الاثنين', 16),
    ('الثلاثاء', 17),
    ('الأربعاء', 18),
    ('الخميس', 19),
  ];
  int _day = 2;

  late final List<(String, String, List<_Reading>)> _sections = [
    (
      'عشية',
      _moon,
      [_Reading('مزمور وإنجيل عشية', 'مز ٨٩ : ١٤ — لو ٦ : ١٧-٢٣', done: true)],
    ),
    (
      'باكر',
      QI.sun,
      [_Reading('مزمور وإنجيل باكر', 'مز ٦٧ : ٣٥ — مت ١٠ : ١-٨', done: true)],
    ),
    (
      'القداس',
      QI.church,
      [
        _Reading('البولس', 'رو ٨ : ٢٨-٣٩'),
        _Reading('الكاثوليكون', '١ بط ٥ : ١-١١'),
        _Reading('الإبركسيس', 'أع ١٤ : ١-١٨'),
        _Reading('السنكسار', 'قراءة سير قديسي اليوم', route: Routes.senksar),
        _Reading(
          'مزمور وإنجيل القداس',
          'مز ٦٧ : ٣ — مت ٥ : ١-١٦',
          route: Routes.chapter,
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final all = _sections.expand((s) => s.$3).toList();
    final done = all.where((r) => r.done).length;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'القراءات اليومية',
            subtitle: 'الاثنين ١٦ نوفمبر · ٧ هاتور ١٧٤٣',
            trailing: Semantics(
              button: true,
              label: 'اختيار يوم',
              child: QTap(
                radius: 12,
                onTap: () => qToast(context, 'اختار يوم من الشريط'),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: QC.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: QC.border),
                  ),
                  alignment: Alignment.center,
                  child: QIcon.raw(_calendar, size: 18, color: QC.brown),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Row(
                  children: [
                    for (var i = 0; i < _days.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: _dayBtn(i)),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                _progress(done, all.length),
                for (final s in _sections) ...[
                  const SizedBox(height: 14),
                  _section(s.$1, s.$2, s.$3),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayBtn(int i) {
    final on = i == _day;
    return GestureDetector(
      onTap: () => setState(() => _day = i),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: on ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(16),
          border: on ? null : Border.all(color: QC.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _days[i].$1,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: QT.plex(11, c: on ? QC.onBrownSoft : QC.muted),
            ),
            const SizedBox(height: 2),
            Text(
              _ar(_days[i].$2),
              style: QT.kufi(
                18,
                w: FontWeight.w800,
                c: on ? QC.white : QC.text,
                h: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progress(int done, int total) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: QC.green,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'قراءات النهاردة',
                style: QT.kufi(16, w: FontWeight.w800, c: QC.white),
              ),
            ),
            Text(
              'قريت ${_ar(done)} من ${_ar(total)}',
              style: QT.plex(
                13,
                w: FontWeight.w600,
                c: QC.adapt(const Color(0xFFE6EFD6)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 8,
            color: const Color(0x38000000),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: total == 0 ? 0 : done / total,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: QC.surface,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _section(String title, String icon, List<_Reading> items) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: QC.tan,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: QIcon.raw(icon, size: 18, color: QC.brown),
              ),
              const SizedBox(width: 8),
              Text(title, style: QT.kufi(16)),
            ],
          ),
        ),
        for (var i = 0; i < items.length; i++)
          _row(items[i], last: i == items.length - 1),
      ],
    ),
  );

  Widget _row(_Reading r, {required bool last}) => InkWell(
    onTap: () {
      if (r.route != null) {
        Navigator.of(context).pushNamed(r.route!);
      } else {
        qToast(context, r.title);
      }
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: QC.border)),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            checked: r.done,
            label: r.done ? 'تمت القراءة' : 'علّم كمقروءة',
            child: GestureDetector(
              onTap: () => setState(() => r.done = !r.done),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: r.done ? QC.green : null,
                  shape: BoxShape.circle,
                  border: r.done
                      ? null
                      : Border.all(color: QC.dashed, width: 2),
                ),
                alignment: Alignment.center,
                child: r.done
                    ? const QIcon.raw(
                        _check,
                        size: 14,
                        color: QC.white,
                        stroke: 3,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.title,
                  style: QT.plex(
                    15,
                    w: FontWeight.w600,
                    c: r.done ? QC.muted : QC.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(r.sub, style: QT.plex(13, c: QC.muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          QIcon(QI.chevron, size: 18, color: QC.muted),
        ],
      ),
    ),
  );
}
