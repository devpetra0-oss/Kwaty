import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

/// الأجبية — the hours, with the one for the current time on top.
/// No artboard; built in the design's visual language (like Books / Senksar).
class AgpyaScreen extends StatefulWidget {
  const AgpyaScreen({super.key});

  @override
  State<AgpyaScreen> createState() => _AgpyaScreenState();
}

class _AgpyaScreenState extends State<AgpyaScreen> {
  List<AgpyaHour>? _hours;
  bool _failed = false;

  static const _otherPrayers = 9; // صلوات أخرى

  /// Which hour to suggest now (ids as in the old app's DB).
  static int hourFor(DateTime t) {
    final h = t.hour;
    if (h < 6) return 7; // نصف الليل
    if (h < 9) return 1; // باكر
    if (h < 12) return 2; // الثالثة
    if (h < 15) return 3; // السادسة
    if (h < 17) return 4; // التاسعة
    if (h < 19) return 5; // الغروب
    if (h < 22) return 6; // النوم
    return 7;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final h = await AgpyaDb.hours();
      if (mounted) setState(() => _hours = h);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _open(AgpyaHour h) => Navigator.of(context).pushNamed(
    Routes.agpyaHour,
    arguments: {'id': h.id, 'name': h.name, 'intro': h.intro},
  );

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'الأجبية', subtitle: 'صلوات السواعي'),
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
            Text('مقدرناش نفتح الأجبية', style: QT.plex(15, c: QC.muted)),
            const SizedBox(height: 14),
            QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
          ],
        ),
      );
    }
    final hours = _hours;
    if (hours == null) {
      return QSkeleton.fill(QSkeleton.list(count: 8));
    }
    final nowId = hourFor(DateTime.now());
    final now = hours.where((h) => h.id == nowId).firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        if (now != null) ...[_nowCard(now), const SizedBox(height: 20)],
        const QSectionTitle('السواعي'),
        const SizedBox(height: 12),
        for (final h in hours.where((h) => h.id != _otherPrayers)) ...[
          QListTile(
            icon: h.id == 7 || h.id == 6 || h.id == 8 ? QI.candle : QI.sun,
            iconBg: h.id == nowId ? QC.greenSoft : QC.tan,
            iconFg: h.id == nowId ? QC.green : QC.brown,
            title: h.name,
            subtitle: '${_ar(h.parts)} قطعة',
            onTap: () => _open(h),
          ),
          const SizedBox(height: 10),
        ],
        for (final h in hours.where((h) => h.id == _otherPrayers)) ...[
          const SizedBox(height: 10),
          const QSectionTitle('صلوات أخرى'),
          const SizedBox(height: 12),
          QListTile(
            icon: QI.heart,
            iconBg: QC.rose,
            title: 'صلوات لكل مناسبة',
            subtitle: 'التوبة، التناول، المذاكرة، الأكل، وغيرها',
            onTap: () => _open(h),
          ),
        ],
      ],
    );
  }

  Widget _nowCard(AgpyaHour h) => QTap(
    radius: 24,
    onTap: () => _open(h),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        color: QC.brown,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              left: -34,
              top: -32,
              child: QCross(size: 96, color: QC.white, opacity: 0.08),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                QPill(
                  'صلاة الوقت ده',
                  bg: QC.gold,
                  fg: QC.brownDark,
                  fontSize: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  h.name,
                  style: QT.kufi(22, w: FontWeight.w800, c: QC.white),
                ),
                if (h.intro != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    h.intro!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: QT.plex(13, c: QC.onBrownSoft, h: 1.6),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'ابدأ الصلاة',
                      style: QT.plex(14, w: FontWeight.w700, c: QC.goldSoft),
                    ),
                    const SizedBox(width: 4),
                    QIcon(QI.chevron, size: 16, color: QC.goldSoft, stroke: 2),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  static String _ar(int n) {
    const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }
}
