import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyTraining.dc.html — the day's exercise (Daily.xml) + "جرّب النهاردة"
/// checklist.
class DailyTrainingScreen extends StatelessWidget {
  const DailyTrainingScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'تدريب يومي',
    has: (c) => c.exercise != null,
    copyText: (c) => DailyContent.paragraphs(c.exercise).join('\n\n'),
    builder: (context, scale, offset, c) => [
      DailyHero(
        color: QC.green,
        icon: QI.target,
        label: 'تدريب اليوم',
        title: 'تدريب يومي',
      ),
      DailyArticle(
        paragraphs: DailyContent.paragraphs(c.exercise),
        scale: scale,
      ),
      _Checklist(key: ValueKey(offset), dayOffset: offset),
    ],
  );
}

class _Checklist extends StatefulWidget {
  final int dayOffset;
  const _Checklist({super.key, required this.dayOffset});

  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  static const _items = [
    'صلّيت مزمور النهاردة',
    'قريت أصحاح من الكتاب',
    'حضرت اجتماع أو قداس',
  ];
  List<bool> _done = [true, false, false]; // design default

  String get _key {
    final d = DateTime.now().add(Duration(days: widget.dayOffset));
    return 'training_${d.year}-${d.month}-${d.day}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = p.getStringList(_key);
      if (saved != null && saved.length == _items.length && mounted) {
        setState(() => _done = saved.map((e) => e == '1').toList());
      }
    } catch (_) {}
  }

  Future<void> _toggle(int i) async {
    setState(() => _done[i] = !_done[i]);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key, _done.map((e) => e ? '1' : '0').toList());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('جرّب النهاردة', style: QT.kufi(16)),
        ),
        for (var i = 0; i < _items.length; i++) _row(i),
      ],
    ),
  );

  Widget _row(int i) => Semantics(
    checked: _done[i],
    label: _items[i],
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggle(i),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: i < _items.length - 1
              ? Border(bottom: BorderSide(color: QC.border))
              : null,
        ),
        child: Row(
          children: [
            _box(_done[i]),
            const SizedBox(width: 12),
            Expanded(child: Text(_items[i], style: QT.plex(15))),
          ],
        ),
      ),
    ),
  );

  Widget _box(bool on) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: on ? QC.green : QC.surface,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: on ? QC.green : QC.dashed, width: 1.5),
    ),
    alignment: Alignment.center,
    child: on
        ? const QIcon(
            '<path d="M5 12l5 5 9-10"/>',
            size: 16,
            color: QC.white,
            stroke: 2.6,
          )
        : null,
  );
}
