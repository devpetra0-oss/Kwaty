// Shared layout for the 7 daily-content screens (Daily*.dc.html).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/daily_journey.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../bible/verse_favorites.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

const _days = [
  'الإثنين',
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

String arabicDigits(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}

/// "الأحد ١٥ نوفمبر"
String arabicDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${arabicDigits(d.day)} ${_months[d.month - 1]}';

/// Heart icon with fill="currentColor" so it renders filled when saved.
const _heartFilled =
    '<path fill="currentColor" d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>';

/// Body builder receives the current text scale (font-size button), the
/// day offset from today (prev/next buttons) and that day's content.
typedef DailyBodyBuilder =
    List<Widget> Function(
      BuildContext context,
      double scale,
      int dayOffset,
      DailyContent content,
    );

/// Shared page for the daily-content screens. Loads the content of the
/// shown day from content.db (the old app's Daily.xml) and passes it to
/// [builder].
class DailyScaffold extends StatefulWidget {
  final String title;
  final DailyBodyBuilder builder;

  /// Whether a day has this screen's content (else an earlier day is shown).
  final bool Function(DailyContent c) has;

  /// Plain text used by نسخ / مشاركة.
  final String Function(DailyContent c) copyText;

  /// When the page is built around a verse, the heart saves it to
  /// «آياتي المحفوظة» and «صورة» puts it on the share card.
  final String? Function(DailyContent c)? verse;
  final String? Function(DailyContent c)? verseRef;

  const DailyScaffold({
    super.key,
    required this.title,
    required this.builder,
    required this.has,
    required this.copyText,
    this.verse,
    this.verseRef,
  });

  @override
  State<DailyScaffold> createState() => _DailyScaffoldState();
}

class _DailyScaffoldState extends State<DailyScaffold>
    with ReadingFontListener {
  /// Shared reading size (Settings / any page), remembered.
  int get _level => ReadingFont.level.value;
  int _offset = 0;
  bool _fav = false;

  DailyContent? _content;
  bool _failed = false;
  int _seq = 0;

  String? get _verse => _content == null ? null : widget.verse?.call(_content!);
  String? get _verseRef =>
      _content == null ? null : widget.verseRef?.call(_content!);
  bool get _hasVerse =>
      (_verse?.isNotEmpty ?? false) && (_verseRef?.isNotEmpty ?? false);

  DateTime get _date {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + _offset);
  }

  @override
  void initState() {
    super.initState();
    ReadingDb.changes.addListener(_loadFav);
    DailyDb.changes.addListener(_load);
    _load();
    // Opened for today: a step of «رحلتك النهاردة» on the home is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) DailyJourney.mark(ModalRoute.of(context)?.settings.name);
    });
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_loadFav);
    DailyDb.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_seq;
    setState(() => _failed = false);
    try {
      final c = await DailyDb.forDate(_date, has: widget.has);
      if (id != _seq || !mounted) return;
      setState(() {
        _content = c;
        _failed = c == null;
        _fav = false;
      });
      _loadFav();
    } catch (_) {
      if (id == _seq && mounted) setState(() => _failed = true);
    }
  }

  void _shift(int d) {
    _offset += d;
    _load();
  }

  Future<void> _loadFav() async {
    if (!_hasVerse) return;
    try {
      final saved = await VerseFavorites.isSaved(_verseRef!);
      if (mounted) setState(() => _fav = saved);
    } catch (_) {}
  }

  Future<void> _toggleFav() async {
    if (!_hasVerse) {
      setState(() => _fav = !_fav);
      qToast(context, _fav ? 'اتحفظت في المفضلة' : 'اتشالت من المفضلة');
      return;
    }
    try {
      final on = await VerseFavorites.toggle(_verseRef!, _verse!);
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

  @override
  Widget build(BuildContext context) {
    final scale = ReadingFont.factor;
    final c = _content;
    // Content from an earlier day (this day has none for this screen).
    final shownFrom = c != null && !DateUtils.isSameDay(c.date, _date)
        ? c.date
        : null;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: widget.title,
            subtitle: arabicDate(_date),
            trailing: QSquareButton(
              icon: _fav ? _heartFilled : QI.heart,
              iconColor: QC.brown,
              semantic: 'حفظ في المفضلة',
              onTap: c == null ? null : _toggleFav,
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (c != null) ...[
                          if (shownFrom != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                'مفيش محتوى ليوم ${arabicDate(_date)}، ودي بتاعة ${arabicDate(shownFrom)}',
                                style: QT.plex(12.5, c: QC.muted),
                              ),
                            ),
                          ..._gapped(
                            widget.builder(context, scale, _offset, c),
                          ),
                        ] else if (_failed)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Column(
                              children: [
                                Text(
                                  'مقدرناش نفتح محتوى اليوم',
                                  style: QT.plex(15, c: QC.muted),
                                ),
                                const SizedBox(height: 14),
                                QButton.outline(
                                  label: 'حاول تاني',
                                  onTap: _load,
                                  height: 44,
                                ),
                              ],
                            ),
                          )
                        else
                          QSkeleton.text(
                            padding: const EdgeInsets.only(top: 24),
                            title: false,
                          ),
                        const Spacer(),
                        const SizedBox(height: 16),
                        _actions(context),
                        const SizedBox(height: 16 + 4),
                        _dayNav(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _gapped(List<Widget> items) => [
    for (var i = 0; i < items.length; i++) ...[
      if (i > 0) const SizedBox(height: 16),
      items[i],
    ],
  ];

  Widget _actions(BuildContext context) {
    final c = _content;
    final text = c == null ? '' : widget.copyText(c);
    void copy(String msg) {
      Clipboard.setData(ClipboardData(text: text));
      qToast(context, msg);
    }

    return Row(
      children: [
        _ActionButton(
          icon: QI.share,
          label: 'مشاركة',
          onTap: () {
            if (text.isNotEmpty) {
              SharePlus.instance.share(ShareParams(text: text));
            }
          },
        ),
        const SizedBox(width: 10),
        _ActionButton(
          icon: QI.image,
          label: 'صورة',
          onTap: () => Navigator.of(context).pushNamed(
            Routes.verseShare,
            arguments: _hasVerse
                ? {
                    'verse': _verse,
                    'reference': _verseRef,
                    'label': widget.title,
                  }
                : null,
          ),
        ),
        const SizedBox(width: 10),
        _ActionButton(
          icon: QI.copy,
          label: 'نسخ',
          onTap: () => copy('اتنسخ النص'),
        ),
        const SizedBox(width: 10),
        _ActionButton(
          icon: QI.zoomIn,
          label: 'تكبير',
          onTap: _level < ReadingFont.count - 1
              ? () => ReadingFont.set(_level + 1)
              : null,
        ),
        const SizedBox(width: 10),
        _ActionButton(
          icon: QI.zoomOut,
          label: 'تصغير',
          onTap: _level > 0 ? () => ReadingFont.set(_level - 1) : null,
        ),
      ],
    );
  }

  Widget _dayNav() => Row(
    children: [
      Expanded(
        child: _NavButton(
          label: 'اليوم السابق',
          icon: QI.back,
          outlined: true,
          onTap: () => _shift(-1),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _NavButton(
          label: 'اليوم التالي',
          icon: QI.chevron,
          outlined: false,
          onTap: _offset >= 0 ? null : () => _shift(1),
        ),
      ),
    ],
  );
}

/// Dimmed and inactive when [onTap] is null (e.g. text size at its limit).
class _ActionButton extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback? onTap;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: QTap(
        onTap: onTap,
        radius: 16,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: QC.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: QC.border),
          ),
          child: Opacity(
            opacity: onTap == null ? 0.35 : 1,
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
    ),
  );
}

/// اليوم السابق (outlined, icon before text) / اليوم التالي (filled, icon after).
class _NavButton extends StatelessWidget {
  final String label;
  final String icon;
  final bool outlined;
  final VoidCallback? onTap;
  const _NavButton({
    required this.label,
    required this.icon,
    required this.outlined,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = outlined ? QC.brown : QC.white;
    final ic = QIcon(icon, size: 18, color: fg, stroke: 2.2);
    final text = Text(label, style: QT.kufi(15, c: fg));
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: QTap(
        onTap: onTap,
        radius: 16,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : QC.brown,
            borderRadius: BorderRadius.circular(16),
            border: outlined ? Border.all(color: QC.brown, width: 1.5) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: outlined
                ? [ic, const SizedBox(width: 6), text]
                : [text, const SizedBox(width: 6), ic],
          ),
        ),
      ),
    );
  }
}

/// Colored hero card: big faded white cross top-left, icon tile + label/title.
class DailyHero extends StatelessWidget {
  final Color color;
  final String icon;
  final String label;
  final String title;
  final Widget? extra;
  const DailyHero({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    required this.title,
    this.extra,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      color: color,
      padding: const EdgeInsets.all(20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: -38,
            top: -38,
            child: QCross(size: 110, color: QC.white, opacity: 0.08),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: QC.surface.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: QIcon(icon, size: 28, color: QC.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: QT.plex(
                            13,
                            w: FontWeight.w600,
                            c: QC.white.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          style: QT.kufi(22, w: FontWeight.w800, c: QC.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (extra != null) ...[const SizedBox(height: 14), extra!],
            ],
          ),
        ],
      ),
    ),
  );
}

/// Tan blockquote with a 3px gold bar on the right edge (inset shadow in design).
class DailyQuote extends StatelessWidget {
  final String text;
  final String reference;
  final double scale;
  const DailyQuote({
    super.key,
    required this.text,
    required this.reference,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Container(
      color: QC.tan,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(text, style: QT.amiri(18 * scale, c: QC.brown, h: 1.85)),
                const SizedBox(height: 8),
                Text(
                  reference,
                  style: QT.plex(13, w: FontWeight.w700, c: QC.amber),
                ),
              ],
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 3, color: QC.gold),
          ),
        ],
      ),
    ),
  );
}

/// White article card of Amiri paragraphs, optional footer (e.g. signature).
class DailyArticle extends StatelessWidget {
  final List<String> paragraphs;
  final double scale;
  final Widget? footer;
  const DailyArticle({
    super.key,
    required this.paragraphs,
    this.scale = 1,
    this.footer,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < paragraphs.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Text(paragraphs[i], style: QT.amiri(19 * scale, h: 1.95)),
        ],
        if (footer != null) ...[const SizedBox(height: 12), footer!],
      ],
    ),
  );
}

/// Dashed top border + cross + name (Fathers signature).
class DailySignature extends StatelessWidget {
  final String name;
  const DailySignature(this.name, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 1, child: CustomPaint(painter: _DashPainter())),
      const SizedBox(height: 6),
      Row(
        children: [
          const QCross(size: 14),
          const SizedBox(width: 8),
          Text(name, style: QT.kufi(15, c: QC.brown)),
        ],
      ),
    ],
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = QC.border
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, 0.5),
        Offset((x + 3).clamp(0, size.width), 0.5),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}
