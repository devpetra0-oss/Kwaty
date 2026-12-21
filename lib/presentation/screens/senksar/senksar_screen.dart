import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/coptic_date.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../common/text_reader_screen.dart';
import '../verse/verse_screen.dart' show arabicDateLabel, toArabicDigits;

/// السنكسار — no artboard; built in the design's visual language
/// (header like Books.dc.html, brown hero like the verse card on Main).
/// Text from the old app's database, by Coptic date (today by default).
class SenksarScreen extends StatefulWidget {
  const SenksarScreen({super.key});

  @override
  State<SenksarScreen> createState() => _SenksarScreenState();
}

class _SenksarScreenState extends State<SenksarScreen> {
  static const _prev = '<path d="M9 6l6 6-6 6"/>'; // RTL: points right = back
  static const _next = '<path d="M15 6l-6 6 6 6"/>';

  final _today = CopticDate.today();
  late CopticDate _date = _today;
  SenksarDay? _day;
  bool _failed = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = ++_seq;
    setState(() {
      _day = null;
      _failed = false;
    });
    try {
      final d = await SenksarDb.day(_date.month, _date.day);
      if (id == _seq && mounted) setState(() => _day = d);
    } catch (_) {
      if (id == _seq && mounted) setState(() => _failed = true);
    }
  }

  void _shift(int days) {
    _date = _date.addDays(days);
    _load();
  }

  String get _copticLabel => '${toArabicDigits(_date.day)} ${_date.monthName}';

  void _openEntry(SenksarEntry e) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TextReaderScreen(
        title: 'السنكسار',
        subtitle: _copticLabel,
        sections: [ReaderSection(e.title, e.body)],
      ),
    ),
  );

  void _openDifnar(SenksarDay d) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TextReaderScreen(
        title: 'الدفنار',
        subtitle: _copticLabel,
        intro: d.difnarTitle,
        sections: [
          if (d.difnarAdam != null) ReaderSection('آدام', d.difnarAdam!),
          if (d.difnarWatos != null) ReaderSection('واطس', d.difnarWatos!),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'السنكسار', subtitle: 'سير القديسين'),
          Expanded(
            child: GestureDetector(
              // Swipe between days (RTL: swipe left = next day).
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() > 300) _shift(v < 0 ? 1 : -1);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  _dateCard(),
                  const SizedBox(height: 18),
                  QSectionTitle(
                    _date == _today ? 'تذكارات النهاردة' : 'تذكارات اليوم',
                    action: _date == _today ? null : 'النهاردة',
                    onAction: () {
                      _date = _today;
                      _load();
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_failed)
                    _note('مقدرناش نفتح السنكسار', retry: _load)
                  else if (day == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: QSkeleton.text(padding: EdgeInsets.zero),
                    )
                  else if (day.entries.isEmpty)
                    _note('مفيش تذكارات مسجّلة لليوم ده')
                  else
                    for (final e in day.entries) ...[
                      _saintCard(e),
                      const SizedBox(height: 12),
                    ],
                  if (day != null && day.hasDifnar) ...[
                    const SizedBox(height: 8),
                    QListTile(
                      icon: QI.music,
                      iconBg: QC.greenSoft,
                      iconFg: QC.green,
                      title: 'الدفنار',
                      subtitle: 'تمجيد اليوم بلحن آدام وواطس',
                      onTap: () => _openDifnar(day),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(String text, {VoidCallback? retry}) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: QT.plex(15, w: FontWeight.w600, c: QC.muted),
        ),
        if (retry != null) ...[
          const SizedBox(height: 14),
          QButton.outline(label: 'حاول تاني', onTap: retry, height: 44),
        ],
      ],
    ),
  );

  Widget _arrow(String icon, String label, VoidCallback onTap) => Semantics(
    button: true,
    label: label,
    child: QTap(
      radius: 14,
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: QC.surface.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: QIcon(icon, size: 20, color: QC.white, stroke: 2.2),
      ),
    ),
  );

  Widget _dateCard() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      color: QC.brown,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 30,
            top: -32,
            child: QCross(size: 96, color: QC.white, opacity: 0.08),
          ),
          Row(
            children: [
              _arrow(_prev, 'اليوم اللي قبله', () => _shift(-1)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    QPill(
                      _date == _today
                          ? 'النهاردة'
                          : '${toArabicDigits(_date.year)} ش',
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
                      _copticLabel,
                      style: QT.kufi(24, w: FontWeight.w800, c: QC.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      arabicDateLabel(_date.toGregorian()),
                      style: QT.plex(13, c: QC.onBrownSoft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _arrow(_next, 'اليوم اللي بعده', () => _shift(1)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _saintCard(SenksarEntry e) => QCard(
    onTap: () => _openEntry(e),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            QIconBox(
              icon: QI.candle,
              size: 44,
              iconSize: 22,
              radius: 14,
              bg: QC.rose,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(e.title, style: QT.kufi(16))),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          e.body,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: QT.plex(14, c: QC.muted, h: 1.6),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Spacer(),
            Text(
              'اقرأ السيرة',
              style: QT.plex(13, w: FontWeight.w600, c: QC.brown),
            ),
            const SizedBox(width: 2),
            QIcon(QI.chevron, size: 16, color: QC.brown, stroke: 2),
          ],
        ),
      ],
    ),
  );
}
