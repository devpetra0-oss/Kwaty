import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/coptic_date.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../common/liturgy_reader_screen.dart';
import '../verse/verse_screen.dart' show toArabicDigits;

/// الأبصلمودية الكيهكية — تسبحة العشية وتسبحة نصف الليل, from the old app's
/// database (Arabic + Coptic).
class KiahkScreen extends StatefulWidget {
  const KiahkScreen({super.key});

  @override
  State<KiahkScreen> createState() => _KiahkScreenState();
}

class _KiahkScreenState extends State<KiahkScreen> {
  List<(LiturgyItem, List<LiturgyItem>)>? _parts;
  bool _failed = false;
  int _part = 0;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final p = await KiahkDb.parts();
      if (mounted) setState(() => _parts = p);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _open(LiturgyItem t, String part) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => LiturgyReaderScreen(
        title: t.name,
        subtitle: part,
        load: () => KiahkDb.title(t.id, t.name),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(
            title: 'أبصالية كيهك',
            subtitle: 'الأبصلمودية الكيهكية',
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('مقدرناش نفتح التسبحة', style: QT.plex(15, c: QC.muted)),
            const SizedBox(height: 14),
            QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
          ],
        ),
      );
    }
    final parts = _parts;
    if (parts == null || parts.isEmpty) {
      return QSkeleton.fill(QSkeleton.list(count: 8, height: 64));
    }
    final (part, titles) = parts[_part.clamp(0, parts.length - 1)];
    final q = _query.text.trim();
    final shown = q.isEmpty
        ? titles
        : titles.where((t) => t.name.contains(q)).toList();
    final today = CopticDate.today();
    final inKiahk = today.month == 4;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _hero(inKiahk, today),
        const SizedBox(height: 16),
        QSegmented(
          items: [for (final p in parts) p.$1.name],
          index: _part,
          onChanged: (i) => setState(() => _part = i),
        ),
        const SizedBox(height: 12),
        QSearchBox(
          controller: _query,
          hint: 'ابحث في ${part.name}',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text('مفيش نتائج', style: QT.plex(14, c: QC.muted)),
            ),
          ),
        for (var i = 0; i < shown.length; i++) ...[
          QCard(
            onTap: () => _open(shown[i], part.name),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            radius: 16,
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    toArabicDigits(titles.indexOf(shown[i]) + 1),
                    style: QT.plex(13, w: FontWeight.w700, c: QC.amber),
                  ),
                ),
                Expanded(child: Text(shown[i].name, style: QT.kufi(14.5))),
                QIcon(QI.chevron, size: 18, color: QC.muted, stroke: 2),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _hero(bool inKiahk, CopticDate today) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      color: QC.green,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: -34,
            top: -32,
            child: QCross(size: 110, color: QC.white, opacity: 0.1),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              QPill(
                inKiahk
                    ? 'إحنا في كيهك · ${toArabicDigits(today.day)} كيهك'
                    : 'تسابيح شهر كيهك',
                bg: QC.goldSoft,
                fg: QC.greenDark,
                fontSize: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'الإبصلمودية المقدسة التي تخدم شهر كيهك',
                style: QT.kufi(18, w: FontWeight.w800, c: QC.white),
              ),
              const SizedBox(height: 6),
              Text(
                'عربي وقبطي · تسبحة العشية وتسبحة نصف الليل',
                style: QT.plex(13, c: QC.greenPale),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
