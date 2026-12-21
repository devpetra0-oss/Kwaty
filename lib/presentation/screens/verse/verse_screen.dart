import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../bible/verse_favorites.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

const _arDays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _arMonths = [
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

String toArabicDigits(Object n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : d[i];
  }).join();
}

/// e.g. "الأحد ١٥ نوفمبر"
String arabicDateLabel(DateTime d) =>
    '${_arDays[d.weekday - 1]} ${toArabicDigits(d.day)} ${_arMonths[d.month - 1]}';

/// Verse.dc.html
class VerseScreen extends StatefulWidget {
  const VerseScreen({super.key});

  @override
  State<VerseScreen> createState() => _VerseScreenState();
}

class _VerseScreenState extends State<VerseScreen> {
  // The day's verse from Daily.xml (content.db).
  String _verse = '';
  String _ref = ''; // as in the source, e.g. "1بط 1 : 16"
  bool _loading = true;

  double _fontSize = 22;
  bool _fav = false;
  int _dayOffset = 0;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    ReadingDb.changes.addListener(_loadFav);
    DailyDb.changes.addListener(_load);
    _load();
  }

  Future<void> _load() async {
    final id = ++_seq;
    setState(() => _loading = true);
    final n = DateTime.now();
    try {
      final c = await DailyDb.forDate(
        DateTime(n.year, n.month, n.day + _dayOffset),
        has: (c) => c.verse != null,
      );
      if (id != _seq || !mounted) return;
      setState(() {
        _verse = c?.verse ?? '';
        _ref = c?.verseRef ?? '';
        _loading = false;
        _fav = false;
      });
      _loadFav();
    } catch (_) {
      if (id == _seq && mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_loadFav);
    DailyDb.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _loadFav() async {
    if (_ref.isEmpty) return;
    try {
      final saved = await VerseFavorites.isSaved(_ref);
      if (mounted) setState(() => _fav = saved);
    } catch (_) {}
  }

  Future<void> _toggleFav() async {
    if (_ref.isEmpty) return;
    try {
      final on = await VerseFavorites.toggle(_ref, _verse);
      if (!mounted) return;
      if (on == null) {
        qToast(context, 'معرفناش نحفظ الآية دي');
        return;
      }
      setState(() => _fav = on);
      qToast(context, on ? 'اتحفظت في آياتك المحفوظة' : 'اتشالت من المحفوظات');
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نحفظ الآية');
    }
  }

  void _shift(int d) {
    if (_dayOffset + d > 0) {
      qToast(context, 'آية بكرة لسه منزلتش');
      return;
    }
    _dayOffset += d;
    _load();
  }

  String get _prettyRef => prettyVerseRef(_ref);
  String get _shareText => '«$_verse»\n$_prettyRef';

  void _openShare() => Navigator.of(context).pushNamed(
    Routes.verseShare,
    arguments: _verse.isEmpty
        ? null
        : {'verse': _verse, 'reference': _prettyRef, 'label': 'آية اليوم'},
  );

  @override
  Widget build(BuildContext context) {
    final date = DateTime.now().add(Duration(days: _dayOffset));
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'آية اليوم',
            subtitle: arabicDateLabel(date),
            trailing: QSquareButton(
              icon: _fav
                  ? '<path fill="currentColor" d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>'
                  : QI.heart,
              iconColor: QC.brown,
              semantic: 'إضافة للمفضلة',
              onTap: _toggleFav,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - 40),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _article(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _action(QI.share, 'مشاركة', () {
                              if (_verse.isNotEmpty) {
                                SharePlus.instance.share(
                                  ShareParams(text: _shareText),
                                );
                              }
                            }),
                            const SizedBox(width: 10),
                            _action(QI.image, 'صورة', _openShare),
                            const SizedBox(width: 10),
                            _action(QI.copy, 'نسخ', () {
                              Clipboard.setData(
                                ClipboardData(text: _shareText),
                              );
                              qToast(context, 'اتنسخت الآية');
                            }),
                            const SizedBox(width: 10),
                            _action(
                              QI.video,
                              'استماع',
                              () => qToast(context, 'الاستماع هيكون متاح قريب'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _fontRow(),
                        const Spacer(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: QButton.outline(
                                label: 'اليوم السابق',
                                leadingIcon: QI.back,
                                onTap: () => _shift(-1),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: QButton(
                                label: 'اليوم التالي',
                                icon: QI.chevron,
                                onTap: () => _shift(1),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _article() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: QC.border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4E140D).withValues(alpha: 0.06),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(top: 0, left: 0, right: 0, child: QPatternBar()),
          const Positioned(bottom: 0, left: 0, right: 0, child: QPatternBar()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              children: [
                const SizedBox(height: 6),
                const QCross(size: 36),
                const SizedBox(height: 18),
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: QSkeleton.lines(4, lineHeight: 16),
                  )
                else if (_verse.isEmpty)
                  Text('مفيش آية لليوم ده', style: QT.plex(15, c: QC.muted))
                else ...[
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 150),
                    style: QT.kufi(_fontSize, w: FontWeight.w600, h: 2),
                    child: Text(_verse, textAlign: TextAlign.center),
                  ),
                  if (_ref.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    QPill(_prettyRef),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(String icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: QCard(
          onTap: onTap,
          radius: 16,
          padding: EdgeInsets.zero,
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                QIcon(icon, size: 22, color: QC.brown),
                const SizedBox(height: 4),
                Text(label, style: QT.plex(12, w: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fontRow() {
    Widget btn(
      String t,
      double fs,
      bool filled,
      VoidCallback onTap,
      String label,
    ) => Semantics(
      button: true,
      label: label,
      child: QTap(
        onTap: onTap,
        radius: 12,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: filled ? QC.brown : QC.tan,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(t, style: QT.kufi(fs, c: filled ? QC.white : QC.brown)),
        ),
      ),
    );
    return QCard(
      radius: 16,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: Text('حجم الخط', style: QT.plex(14, w: FontWeight.w600)),
          ),
          const Spacer(),
          btn('أ-', 14, false, () {
            if (_fontSize > 16) setState(() => _fontSize -= 2);
          }, 'تصغير الخط'),
          const SizedBox(width: 6),
          btn('أ+', 18, true, () {
            if (_fontSize < 32) setState(() => _fontSize += 2);
          }, 'تكبير الخط'),
        ],
      ),
    );
  }
}
