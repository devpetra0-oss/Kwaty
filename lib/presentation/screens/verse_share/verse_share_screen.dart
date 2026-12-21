// شارك الآية — VerseShare.dc.html
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/q_kit.dart';
import 'verse_cards.dart';

const _track = Color(0xFFEFE5D6);

class VerseShareScreen extends StatefulWidget {
  /// The verse to put on the card (defaults to the verse of the day).
  final String verse;
  final String reference;

  /// "آية اليوم" for the daily verse, "من الكتاب المقدس" for a chosen one.
  final String label;

  const VerseShareScreen({
    super.key,
    this.verse = kSampleVerse,
    this.reference = kSampleRef,
    this.label = 'آية اليوم',
  });

  @override
  State<VerseShareScreen> createState() => _VerseShareScreenState();
}

class _VerseShareScreenState extends State<VerseShareScreen> {
  final _captureKey = GlobalKey();

  VerseCardFormat _format = VerseCardFormat.story;
  VerseCardTheme _theme = VerseCardTheme.maroon;
  bool _showRef = true;
  bool _showLogo = true;
  bool _showDate = true;
  bool _showName = false;
  String? _name;

  static const _themes = [
    (VerseCardTheme.maroon, 'مارون'),
    (VerseCardTheme.cream, 'كريمي'),
    (VerseCardTheme.olive, 'زيتوني'),
    (VerseCardTheme.night, 'ليلي'),
  ];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _name = p.getString('name'));
    });
  }

  String get _shareText => '«${widget.verse}»\n${widget.reference}';

  // e.g. "٢٣ نوفمبر"
  static String get _today {
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final now = DateTime.now();
    final day = '${now.day}'.split('').map((c) => d[int.parse(c)]).join();
    return '$day ${months[now.month - 1]}';
  }

  VerseCard _card(VerseCardTheme t) => VerseCard(
    theme: t,
    format: _format,
    verse: widget.verse,
    reference: widget.reference,
    label: widget.label,
    date: _today,
    showReference: _showRef,
    showLogo: _showLogo,
    showDate: _showDate,
    userName: _showName ? _name : null,
  );

  Future<Uint8List?> _capture() async {
    final obj = _captureKey.currentContext?.findRenderObject();
    if (obj is! RenderRepaintBoundary) return null;
    final image = await obj.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _save() async {
    final bytes = await _capture();
    if (!mounted) return;
    if (bytes == null) {
      qToast(context, 'معرفناش نجهّز الصورة، جرّب تاني');
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(
        '${dir.path}/quwwati_verse_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      if (mounted) qToast(context, 'اتحفظت الصورة');
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نحفظ الصورة');
    }
  }

  Future<void> _shareTo(String app) async {
    final bytes = await _capture();
    if (!mounted) return;
    if (bytes == null) {
      qToast(context, 'معرفناش نجهّز الصورة، جرّب تاني');
      return;
    }
    // share_plus opens the system share sheet; the user picks $app there.
    final box = context.findRenderObject() as RenderBox?;
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/quwwati_verse_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: _shareText,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نشارك الصورة على $app');
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: _shareText));
    if (mounted) qToast(context, 'اتنسخ نص الآية');
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'شارك الآية', subtitle: 'اختار الشكل وابعتها'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _preview(),
                  const SizedBox(height: 16),
                  _formatTabs(),
                  const SizedBox(height: 16),
                  _templates(),
                  const SizedBox(height: 16),
                  _options(),
                  const SizedBox(height: 16),
                  _shareCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Preview ──
  Widget _preview() {
    final story = _format == VerseCardFormat.story;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: _track,
        borderRadius: BorderRadius.circular(26),
      ),
      alignment: Alignment.center,
      child: ScaledVerseCard(
        card: _card(_theme),
        width: story ? 223.2 : 280,
        radius: 18,
        captureKey: _captureKey,
        shadow: const [
          BoxShadow(
            color: Color(0x472B1712), // rgba(43,23,18,0.28)
            blurRadius: 36,
            offset: Offset(0, 16),
          ),
        ],
      ),
    );
  }

  // ── Story / post radio group ──
  Widget _formatTabs() {
    Widget tab(VerseCardFormat f, String label, String icon) {
      final on = _format == f;
      final c = on ? QC.brown : QC.muted;
      return Expanded(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: on,
          button: true,
          child: GestureDetector(
            onTap: () => setState(() => _format = f),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 38,
              decoration: BoxDecoration(
                color: on ? QC.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                boxShadow: on
                    ? const [
                        BoxShadow(
                          color: Color(0x142B1712),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  QIcon.raw(icon, size: 15, color: c, stroke: 2),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: QT.plex(13, w: FontWeight.w700, c: c),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _track,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          tab(
            VerseCardFormat.story,
            'ستوري ٩:١٦',
            '<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/>',
          ),
          const SizedBox(width: 4),
          tab(VerseCardFormat.post, 'بوست مربع', QI.image),
        ],
      ),
    );
  }

  // ── Template thumbnails ──
  Widget _templates() {
    final story = _format == VerseCardFormat.story;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'الشكل',
          style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in _themes)
              Semantics(
                button: true,
                selected: _theme == t.$1,
                label: t.$2,
                child: GestureDetector(
                  onTap: () => setState(() => _theme = t.$1),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _theme == t.$1
                                    ? QC.brown
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: ScaledVerseCard(
                              card: _card(t.$1),
                              width: story ? 54 : 66,
                              radius: 10,
                            ),
                          ),
                          if (_theme == t.$1)
                            Positioned(
                              top: -6,
                              left: -6,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: QC.brown,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: QC.bg, width: 2),
                                ),
                                alignment: Alignment.center,
                                child: const QIcon.raw(
                                  '<path d="M5 12l5 5 9-10"/>',
                                  size: 11,
                                  color: QC.white,
                                  stroke: 3.2,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.$2,
                        style: QT.plex(
                          12,
                          w: FontWeight.w700,
                          c: _theme == t.$1 ? QC.brown : QC.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ── Toggle chips ──
  Widget _options() {
    Widget chip(String label, bool on, VoidCallback onTap) {
      final green = QC.green;
      return Semantics(
        button: true,
        toggled: on,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: on
                  ? (QC.dark ? QC.greenSoft : const Color(0xFFEEF3E4))
                  : QC.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? green : QC.border, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                on
                    ? QIcon.raw(
                        '<path d="M5 12l5 5 9-10"/>',
                        size: 13,
                        color: green,
                        stroke: 3,
                      )
                    : QIcon.raw(
                        '<path d="M12 5v14M5 12h14"/>',
                        size: 13,
                        color: QC.muted,
                        stroke: 2.4,
                      ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: QT.plex(
                    12.5,
                    w: FontWeight.w700,
                    c: on ? green : QC.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip('المرجع', _showRef, () => setState(() => _showRef = !_showRef)),
        chip(
          'لوجو قوتي',
          _showLogo,
          () => setState(() => _showLogo = !_showLogo),
        ),
        chip(
          'التاريخ',
          _showDate,
          () => setState(() => _showDate = !_showDate),
        ),
        chip('اسمك', _showName, () {
          if (!_showName && (_name == null || _name!.isEmpty)) {
            qToast(context, 'سجّل اسمك الأول من الإعدادات');
            return;
          }
          setState(() => _showName = !_showName);
        }),
      ],
    );
  }

  // ── Send to ──
  Widget _shareCard() {
    Widget target(
      String label,
      Color bg,
      String icon,
      VoidCallback onTap,
    ) => Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: QIcon.raw(icon, size: 22, color: QC.white, stroke: 2),
              ),
              const SizedBox(height: 6),
              Text(label, style: QT.plex(11.5, w: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: QC.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: Text(
              'ابعتها على',
              style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              target(
                'واتساب',
                const Color(0xFF25A55F),
                QI.send,
                () => _shareTo('واتساب'),
              ),
              target(
                'ستوري',
                const Color(0xFFC13584),
                QI.image,
                () => _shareTo('الستوري'),
              ),
              target(
                'فيسبوك',
                const Color(0xFF3B5998),
                '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>',
                () => _shareTo('فيسبوك'),
              ),
              target(
                'حفظ الصورة',
                QC.brown,
                '<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>',
                _save,
              ),
              target('نسخ النص', QC.muted, QI.copy, _copyText),
            ],
          ),
        ],
      ),
    );
  }
}
