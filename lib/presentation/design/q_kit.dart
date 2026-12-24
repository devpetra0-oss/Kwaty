// Shared design kit matching the "قوتي — Redesign" Claude Design canvas.
// Every screen should build from these pieces so spacing, colors, icons and
// typography stay identical to the design HTML.
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../data/services/home_warmup.dart';

// ─────────────────────────── Colors ───────────────────────────
class QC {
  QC._();

  /// Dark mode is on (Settings → المظهر, see AppTheme). Set by the app root;
  /// every color below follows it on the next build.
  static bool dark = false;
  static bool get _d => dark;

  static Color get bg =>
      _d ? const Color(0xFF14100E) : const Color(0xFFFAF5EC); // page background
  /// Cards, sheets, inputs (white in light mode).
  static Color get surface =>
      _d ? const Color(0xFF1F1815) : const Color(0xFFFFFFFF);

  /// Real white: text and icons on brown / green / photos. Never a card.
  static const white = Color(0xFFFFFFFF);
  static Color get border => _d
      ? const Color(0xFF2E2520)
      : const Color(0xFFEADFCF); // card / button border
  static Color get tan => _d
      ? const Color(0xFF2A211D)
      : const Color(0xFFF3E9D9); // chips, icon tiles
  static Color get text =>
      _d ? const Color(0xFFF2E8DE) : const Color(0xFF2B1712);
  static Color get muted =>
      _d ? const Color(0xFFB09D93) : const Color(0xFF6B5048);
  static Color get navIdle =>
      _d ? const Color(0xFF8F7D73) : const Color(0xFF7D675E);
  static Color get faint =>
      _d ? const Color(0xFF85736A) : const Color(0xFFA08B78);
  static Color get brown =>
      _d ? const Color(0xFFE07F5C) : const Color(0xFF6E2A16); // primary
  static Color get brownDark =>
      _d ? const Color(0xFFEBA488) : const Color(0xFF45180A);
  static const brownDeep = Color(0xFF3A140B);
  static Color get gold =>
      _d ? const Color(0xFFE2A956) : const Color(0xFFD4943A);
  static Color get goldSoft =>
      _d ? const Color(0xFF5C4622) : const Color(0xFFE9CF9F);
  static Color get peach =>
      _d ? const Color(0xFF3A2A1E) : const Color(0xFFF6E3C8);
  static Color get amber =>
      _d ? const Color(0xFFE2A956) : const Color(0xFF8A5A12);
  static Color get rose =>
      _d ? const Color(0xFF3D2420) : const Color(0xFFF3DAD5);
  static Color get roseSoft =>
      _d ? const Color(0xFF3D2420) : const Color(0xFFF6DCD6);
  static const onBrownSoft = Color(0xFFF1D9CC);
  static Color get green =>
      _d ? const Color(0xFF5B8DBE) : const Color(0xFF4C7A1C);
  static const greenDeep = Color(0xFF3F6A17);
  static Color get greenText =>
      _d ? const Color(0xFF9CC0E3) : const Color(0xFF3E5A17);
  static Color get greenDark =>
      _d ? const Color(0xFF9CC0E3) : const Color(0xFF33520F);
  static Color get greenSoft =>
      _d ? const Color(0xFF1C2733) : const Color(0xFFE4ECD3);
  static Color get greenPale =>
      _d ? const Color(0xFF19222C) : const Color(0xFFE9F0DC);
  static Color get greenBorder =>
      _d ? const Color(0xFF2C3E52) : const Color(0xFFD3E0BC);
  static const leaf = Color(0xFF6E9A2E);
  static const leafSoft = Color(0xFFB9D07E);
  static Color get ochre =>
      _d ? const Color(0xFFD9A24A) : const Color(0xFF9A6A1C);
  static Color get cocoa =>
      _d ? const Color(0xFFCDB2A4) : const Color(0xFF5C3A2E);
  static Color get umber =>
      _d ? const Color(0xFFC89A78) : const Color(0xFF7A4A2A);
  static Color get dashed =>
      _d ? const Color(0xFF4A3D34) : const Color(0xFFCDBBA6);
  static Color get dashedText =>
      _d ? const Color(0xFF8C7A6C) : const Color(0xFFB9A48F);
  static Color get red =>
      _d ? const Color(0xFFE0584A) : const Color(0xFFC0392B);

  /// A color written for the light design, as it should look now: the same
  /// in light mode; in dark mode the same hue with the lightness flipped
  /// (a cream tile becomes a dark warm tile, brown text becomes light).
  static Color adapt(Color c) {
    if (!_d) return c;
    final hsl = HSLColor.fromColor(c);
    final l = hsl.lightness;
    final flipped = l > 0.5 ? 0.09 + (1 - l) * 0.9 : 0.92 - l * 0.5;
    return hsl
        .withLightness(flipped.clamp(0.0, 1.0))
        .withSaturation(hsl.saturation * 0.6)
        .toColor()
        .withValues(alpha: c.a);
  }
}

String _hex(Color c) {
  final v = c.toARGB32() & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0')}';
}

// ─────────────────────────── Typography ───────────────────────────
/// All app text uses Almarai (bundled in assets/fonts). `kufi` = headings/buttons,
/// `plex` = body, `amiri` = Bible/prayer text; the names are kept from the old fonts.
class QT {
  QT._();
  static TextStyle kufi(
    double size, {
    FontWeight w = FontWeight.w700,
    Color? c,
    double? h,
  }) => TextStyle(
    fontFamily: 'Almarai',
    fontSize: size,
    fontWeight: w,
    color: c ?? QC.text,
    height: h,
  );
  static TextStyle plex(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? c,
    double? h,
  }) => TextStyle(
    fontFamily: 'Almarai',
    fontSize: size,
    fontWeight: w,
    color: c ?? QC.text,
    height: h,
  );
  static TextStyle amiri(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? c,
    double? h,
  }) => TextStyle(
    fontFamily: 'Almarai',
    fontSize: size,
    fontWeight: w,
    color: c ?? QC.text,
    height: h,
  );

  /// Text-size steps of the reading screens (Bible, Agpeya, prayers);
  /// one per [ReadingFont] level; index 2 (17, medium) is the default.
  static const readingSizes = [14.0, 15.0, 17.0, 20.0, 23.0];

  /// How much reading text is thickened (px each side). Almarai has only
  /// 300/400/700/800 files (w500 shows as Regular, w600 as Bold), so a
  /// weight in between is Regular plus a hair-thin copy on each side.
  /// 0 = Regular, ~0.3 ≈ w550, ~0.6 ≈ Bold.
  static const readingThicken = 0.2;

  /// Body text of the reading screens (Bible, Agpeya, prayers).
  static TextStyle reading(double size, {Color? c}) =>
      amiri(size, c: c, h: 1.85).copyWith(
        shadows: [
          Shadow(color: c ?? QC.text, offset: const Offset(readingThicken, 0)),
          Shadow(color: c ?? QC.text, offset: const Offset(-readingThicken, 0)),
        ],
      );

  /// Coptic text from the old app (stored in the Athanasius font's
  /// Latin-letter encoding). Always render it left-to-right.
  static TextStyle coptic(double size, {Color? c, double? h}) => TextStyle(
    fontFamily: 'Athanasius',
    fontSize: size,
    color: c ?? QC.text,
    height: h,
  );
}

// ─────────────────────────── Icons ───────────────────────────
/// SVG inner markup (viewBox 0 0 24 24) copied 1:1 from the design.
/// For icons not listed here, pass the raw `<path …/>` markup from the
/// design HTML straight to [QIcon.raw].
class QI {
  QI._();
  static const back = '<path d="M9 6l6 6-6 6"/>'; // points right (RTL back)
  // Magnifier with + / − (text size).
  static const zoomIn =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4M11 8v6M8 11h6"/>';
  static const zoomOut =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4M8 11h6"/>';
  static const chevron =
      '<path d="M15 6l-6 6 6 6"/>'; // points left (RTL forward)
  static const home =
      '<path d="M3 11l9-7 9 7"/><path d="M5 10v10h14V10"/><path d="M10 20v-6h4v6"/>';
  static const bible =
      '<path d="M4 4h11a3 3 0 0 1 3 3v13H7a3 3 0 0 1-3-3z"/><path d="M4 17a3 3 0 0 1 3-3h11"/><path d="M11 7v5M8.5 9.5h5"/>';
  static const music =
      '<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>';
  static const church =
      '<path d="M12 2v4M10 4h4"/><path d="M6 21V11l6-5 6 5v10"/><path d="M3 21h18"/><path d="M10 21v-4a2 2 0 0 1 4 0v4"/>';
  static const settings =
      '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-2.9 1.2V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-2.9-1.2l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0-1.2-2.9H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.2-2.9l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 2.9-1.2V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 2.9 1.2l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0 1.2 2.9H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>';
  static const star =
      '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>';
  static const bell =
      '<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>';
  static const heart =
      '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>';
  static const share =
      '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="M8.6 13.5l6.8 4M15.4 6.5l-6.8 4"/>';
  static const image =
      '<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="9" cy="9" r="2"/><path d="M21 15l-5-5L5 21"/>';
  static const copy =
      '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/>';
  static const video =
      '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M10 9l5 3-5 3z"/>';
  static const sun =
      '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>';
  static const target =
      '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>';
  static const candle =
      '<path d="M9 21h6M10 21V10h4v11"/><path d="M12 3c1.5 1.8 1.5 3.2 0 4.5-1.5-1.3-1.5-2.7 0-4.5z"/>';
  static const quote =
      '<path d="M7 7h4v4c0 3-1.5 5-4 6M15 7h4v4c0 3-1.5 5-4 6"/>';
  static const books =
      '<path d="M4 4v16M8 4v16"/><path d="M12 4l4 16"/><path d="M17 4l3 16"/>';
  static const puzzle =
      '<path d="M10 3h4v2.5a1.5 1.5 0 0 0 3 0V5h2a2 2 0 0 1 2 2v3h-1.5a1.5 1.5 0 0 0 0 3H21v4a2 2 0 0 1-2 2h-4v-1.5a1.5 1.5 0 0 0-3 0V19H5a2 2 0 0 1-2-2v-4h1.5a1.5 1.5 0 0 0 0-3H3V7a2 2 0 0 1 2-2h5z"/>';
  static const help =
      '<circle cx="12" cy="12" r="9"/><path d="M9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.7v.5"/><path d="M12 17h.01"/>';
  static const chat =
      '<path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/>';
  static const smile =
      '<circle cx="12" cy="12" r="9"/><path d="M8.5 14a4 4 0 0 0 7 0"/><path d="M9 9.5h.01M15 9.5h.01"/>';
  static const bulb =
      '<path d="M9 18h6M10 21h4"/><path d="M12 3a6 6 0 0 0-4 10.5c.8.8 1 1.5 1 2.5h6c0-1 .2-1.7 1-2.5A6 6 0 0 0 12 3z"/>';
  static const mail =
      '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>';
  static const user =
      '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>';
  static const at =
      '<circle cx="12" cy="12" r="4"/><path d="M16 12v1.5a2.5 2.5 0 0 0 5 0V12a9 9 0 1 0-3.5 7.1"/>';
  static const send = '<path d="M21 3L10 14"/><path d="M21 3l-7 18-4-7-7-4z"/>';
  static const eye =
      '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>';
  static const refresh =
      '<path d="M20 11a8 8 0 0 0-14.5-4.5L4 8"/><path d="M4 4v4h4"/><path d="M4 13a8 8 0 0 0 14.5 4.5L20 16"/><path d="M20 20v-4h-4"/>';
  static const search =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>';
}

/// Stroke icon rendered from design SVG markup. `currentColor` / stroke and
/// fill colors in the markup are recoloured to [color].
class QIcon extends StatelessWidget {
  final String markup;
  final double size;
  final Color? color;
  final double stroke;
  final String viewBox;

  const QIcon(
    this.markup, {
    super.key,
    this.size = 22,
    this.color,
    this.stroke = 1.8,
    this.viewBox = '0 0 24 24',
  });

  /// Same as the default constructor; reads better when passing raw design markup.
  const QIcon.raw(
    this.markup, {
    super.key,
    this.size = 22,
    this.color,
    this.stroke = 1.8,
    this.viewBox = '0 0 24 24',
  });

  @override
  Widget build(BuildContext context) {
    final hex = _hex((color ?? QC.text));
    final body = markup.replaceAll('currentColor', hex);
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox" fill="none" stroke="$hex" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">$body</svg>';
    return QSvg.string(svg, size);
  }
}

// ─────────────────────────── Ornaments ───────────────────────────
/// The coptic cross used as a section bullet and decoration (viewBox 40×40).
class QCross extends StatelessWidget {
  final double size;
  final Color? color;
  final double opacity;
  const QCross({super.key, this.size = 14, this.color, this.opacity = 1});

  @override
  Widget build(BuildContext context) {
    final c = _hex((color ?? QC.gold));
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><g fill="$c">'
        '<rect x="17" y="8" width="6" height="24" rx="1"/><rect x="8" y="17" width="24" height="6" rx="1"/>'
        '<circle cx="20" cy="4" r="2.6"/><circle cx="20" cy="36" r="2.6"/><circle cx="4" cy="20" r="2.6"/><circle cx="36" cy="20" r="2.6"/>'
        '<circle cx="16" cy="5.5" r="2"/><circle cx="24" cy="5.5" r="2"/><circle cx="16" cy="34.5" r="2"/><circle cx="24" cy="34.5" r="2"/>'
        '<circle cx="5.5" cy="16" r="2"/><circle cx="5.5" cy="24" r="2"/><circle cx="34.5" cy="16" r="2"/><circle cx="34.5" cy="24" r="2"/>'
        '</g></svg>';
    final pic = QSvg.string(svg, size);
    return opacity >= 1 ? pic : Opacity(opacity: opacity, child: pic);
  }
}

/// The kit's SVG widget: notes each SVG it draws so the next launch can
/// prepare the home's icons during the splash (see [HomeWarmup]).
class QSvg {
  QSvg._();
  static Widget string(String svg, double size) {
    if (HomeWarmup.seen.length < 300) HomeWarmup.seen.add(svg);
    return SvgPicture.string(svg, width: size, height: size);
  }
}

/// The 12px-high strip of outlined diamonds + dots that edges verse cards.
class QPatternBar extends StatelessWidget {
  final Color? color;
  final double opacity;
  const QPatternBar({super.key, this.color, this.opacity = 0.5});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 12,
    width: double.infinity,
    child: CustomPaint(
      painter: _PatternPainter((color ?? QC.gold).withValues(alpha: opacity)),
    ),
  );
}

class _PatternPainter extends CustomPainter {
  final Color color;
  _PatternPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()..color = color;
    // Design: diamond (8×8 rotated 45°) centred at x=10+20k, dot at x=20+20k, y=6.
    // Painted left→right in absolute coordinates like the SVG.
    for (double x = 10; x < size.width; x += 20) {
      final p = Path()
        ..moveTo(x, 6 - 5.66)
        ..lineTo(x + 5.66, 6)
        ..lineTo(x, 6 + 5.66)
        ..lineTo(x - 5.66, 6)
        ..close();
      canvas.drawPath(p, stroke);
      if (x + 10 < size.width) canvas.drawCircle(Offset(x + 10, 6), 1.3, fill);
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.color != color;
}

// ─────────────────────────── Structure ───────────────────────────
/// Standard page: cream background, safe area, optional fixed bottom bar.
class QPage extends StatelessWidget {
  final Widget child;
  final Color? background;
  const QPage({super.key, required this.child, this.background});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: (background ?? QC.bg),
    body: SafeArea(bottom: false, child: child),
  );
}

/// Square 44×44 outlined button used in headers (back, favourite, …).
class QSquareButton extends StatelessWidget {
  final String icon;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? background;
  final Color? borderColor;
  final double iconSize;
  final String? semantic;
  const QSquareButton({
    super.key,
    required this.icon,
    this.onTap,
    this.iconColor,
    this.background,
    this.borderColor,
    this.iconSize = 22,
    this.semantic,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semantic,
    child: QTap(
      onTap: onTap,
      radius: 14,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: (background ?? QC.surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: (borderColor ?? QC.border)),
        ),
        alignment: Alignment.center,
        child: QIcon(icon, size: iconSize, color: (iconColor ?? QC.text)),
      ),
    ),
  );
}

/// Screen header: [back] — title/subtitle centred — [trailing].
/// Padding 16 20 8 like the design.
class QHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;
  final VoidCallback? onBack;
  final EdgeInsets padding;
  const QHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showBack = true,
    this.onBack,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 8),
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        showBack
            ? QSquareButton(
                icon: QI.back,
                semantic: 'رجوع',
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              )
            : const SizedBox(width: 44, height: 44),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: QT.kufi(18),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: QT.plex(12, c: QC.muted),
                ),
            ],
          ),
        ),
        trailing ?? const SizedBox(width: 44, height: 44),
      ],
    ),
  );
}

/// Section title with the gold cross bullet, plus optional "الكل" link.
class QSectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final double size;
  const QSectionTitle(
    this.title, {
    super.key,
    this.action,
    this.onAction,
    this.size = 17,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const QCross(size: 14),
      const SizedBox(width: 8),
      Expanded(child: Text(title, style: QT.kufi(size))),
      if (action != null)
        // A wider tap area than the small text (it was hard to hit); the
        // padding fits within the title's height, so the layout is the same.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAction,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 16,
              top: 6,
              bottom: 6,
            ),
            child: Text(
              action!,
              style: QT.plex(13, w: FontWeight.w600, c: QC.brown),
            ),
          ),
        ),
    ],
  );
}

/// Text-size buttons for reading screens: magnifier + (bigger) and
/// magnifier − (smaller). [index] is the current step out of [count];
/// a button is dimmed at the end it can't go past.
class QFontZoom extends StatelessWidget {
  final int index;
  final int count;
  final ValueChanged<int> onChanged;
  const QFontZoom({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
  });

  Widget _button(String icon, String label, int next) {
    final enabled = next >= 0 && next < count;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: QTap(
        radius: 14,
        onTap: enabled ? () => onChanged(next) : null,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: QC.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: QC.border),
          ),
          alignment: Alignment.center,
          child: Opacity(
            opacity: enabled ? 1 : 0.35,
            child: QIcon(icon, size: 22, color: QC.brown, stroke: 2.2),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(QI.zoomIn, 'كبّر الخط', index + 1),
      const SizedBox(width: 8),
      _button(QI.zoomOut, 'صغّر الخط', index - 1),
    ],
  );
}

/// Ink-free tap wrapper with a light press feedback.
class QTap extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  const QTap({super.key, required this.child, this.onTap, this.radius = 16});

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      splashColor: QC.brown.withValues(alpha: 0.06),
      highlightColor: QC.brown.withValues(alpha: 0.04),
      child: child,
    ),
  );
}

/// White card with the standard 1px #EADFCF border.
class QCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final List<BoxShadow>? shadow;
  const QCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.color,
    this.borderColor,
    this.borderWidth = 1,
    this.onTap,
    this.shadow,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: (color ?? QC.surface),
        borderRadius: BorderRadius.circular(radius),
        border: borderWidth > 0
            ? Border.all(color: (borderColor ?? QC.border), width: borderWidth)
            : null,
        boxShadow: shadow,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return QTap(onTap: onTap, radius: radius, child: box);
  }
}

/// Rounded square holding an icon (icon tiles in lists & grids).
class QIconBox extends StatelessWidget {
  final String icon;
  final double size;
  final double iconSize;
  final double radius;
  final Color? bg;
  final Color? fg;
  final bool circle;
  const QIconBox({
    super.key,
    required this.icon,
    this.size = 54,
    this.iconSize = 28,
    this.radius = 16,
    this.bg,
    this.fg,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: (bg ?? QC.tan),
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
    ),
    alignment: Alignment.center,
    child: QIcon(icon, size: iconSize, color: (fg ?? QC.brown)),
  );
}

/// List row card: icon tile · title/subtitle · chevron. (Books / Ask / Library)
class QListTile extends StatelessWidget {
  final String icon;
  final String title;
  final String? subtitle;
  final Color? iconBg;
  final Color? iconFg;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? badge;
  const QListTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconBg,
    this.iconFg,
    this.onTap,
    this.trailing,
    this.badge,
  });

  @override
  Widget build(BuildContext context) => QCard(
    onTap: onTap,
    child: Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            QIconBox(
              icon: icon,
              bg: (iconBg ?? QC.tan),
              fg: (iconFg ?? QC.brown),
            ),
            if (badge != null) Positioned(top: -4, left: -4, child: badge!),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: QT.kufi(16)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: QT.plex(13, c: QC.muted, h: 1.5)),
              ],
            ],
          ),
        ),
        trailing ?? QIcon(QI.chevron, size: 20, color: QC.muted),
      ],
    ),
  );
}

/// Small rounded count badge (brown circle with white number).
class QBadge extends StatelessWidget {
  final String text;
  final Color? bg;
  const QBadge(this.text, {super.key, this.bg});
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 22),
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      color: (bg ?? QC.brown),
      borderRadius: BorderRadius.circular(11),
    ),
    alignment: Alignment.center,
    child: Text(
      text,
      style: QT.plex(12, w: FontWeight.w700, c: QC.white),
    ),
  );
}

/// Pill label (e.g. verse reference "١ بطرس ٥ : ١٠").
class QPill extends StatelessWidget {
  final String text;
  final Color? bg;
  final Color? fg;
  final double fontSize;
  final EdgeInsets padding;
  final FontWeight weight;
  const QPill(
    this.text, {
    super.key,
    this.bg,
    this.fg,
    this.fontSize = 14,
    this.weight = FontWeight.w700,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: (bg ?? QC.tan),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: QT.plex(fontSize, w: weight, c: (fg ?? QC.brown)),
    ),
  );
}

/// Filled brown button (height 52/54, radius 16, Kufi 15–17 bold).
class QButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final String? icon; // shown after the label (left side in RTL)
  final String? leadingIcon; // shown before the label (right side in RTL)
  final double height;
  final double fontSize;
  final Color? bg;
  final Color? fg;
  final bool outlined;
  final bool loading;
  final double radius;
  const QButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.leadingIcon,
    this.height = 52,
    this.fontSize = 15,
    this.bg,
    this.fg,
    this.radius = 16,
    this.loading = false,
  }) : outlined = false;

  const QButton.outline({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.leadingIcon,
    this.height = 52,
    this.fontSize = 15,
    this.fg,
    this.radius = 16,
    this.loading = false,
  }) : bg = Colors.transparent,
       outlined = true;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      if (leadingIcon != null) ...[
        QIcon(
          leadingIcon!,
          size: 18,
          color: (fg ?? (outlined ? QC.brown : QC.white)),
          stroke: 2.2,
        ),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: QT.kufi(fontSize, c: (fg ?? (outlined ? QC.brown : QC.white))),
        ),
      ),
      if (icon != null) ...[
        const SizedBox(width: 8),
        QIcon(
          icon!,
          size: 18,
          color: (fg ?? (outlined ? QC.brown : QC.white)),
          stroke: 2.2,
        ),
      ],
    ];
    return QTap(
      onTap: loading ? null : onTap,
      radius: radius,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: (bg ?? QC.brown),
          borderRadius: BorderRadius.circular(radius),
          border: outlined
              ? Border.all(
                  color: (fg ?? (outlined ? QC.brown : QC.white)),
                  width: 1.5,
                )
              : null,
        ),
        alignment: Alignment.center,
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: (fg ?? (outlined ? QC.brown : QC.white)),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
      ),
    );
  }
}

/// Labelled text field: white, 52px, radius 14, 1.5px border, leading icon.
class QField extends StatelessWidget {
  final String? label;
  final String hint;
  final String? icon;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;
  final ValueChanged<String>? onChanged;
  final Color? fill;
  final double height;
  final bool obscure;
  final String? errorText;

  /// Small muted line under the field (e.g. password rules); the error
  /// takes its place when there is one.
  final String? helperText;
  final Widget? suffix;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  /// A picker field: no keyboard, [onTap] opens the picker (e.g. a date).
  final VoidCallback? onTap;
  const QField({
    super.key,
    this.label,
    required this.hint,
    this.icon,
    this.controller,
    this.keyboardType,
    this.textDirection,
    this.onChanged,
    this.fill,
    this.height = 52,
    this.obscure = false,
    this.errorText,
    this.helperText,
    this.suffix,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    final inner = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: (fill ?? QC.surface),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hasError ? QC.red : QC.border, width: 1.5),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            QIcon(icon!, size: 20, color: hasError ? QC.red : QC.muted),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              textDirection: textDirection,
              onChanged: onChanged,
              obscureText: obscure,
              enableSuggestions: !obscure,
              autocorrect: !obscure,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              autofillHints: autofillHints,
              readOnly: onTap != null,
              onTap: onTap,
              showCursor: onTap == null,
              style: QT.plex(16),
              cursorColor: QC.brown,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hint,
                hintTextDirection: TextDirection.rtl,
                hintStyle: QT.plex(16, c: QC.faint),
              ),
            ),
          ),
          ?suffix,
        ],
      ),
    );
    // A picker field opens on a tap anywhere in it, not only on the text.
    final box = onTap == null
        ? inner
        : GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: inner,
          );
    final note = errorText ?? helperText;
    final field = note == null
        ? box
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              box,
              const SizedBox(height: 6),
              Text(
                note,
                style: hasError
                    ? QT.plex(12.5, w: FontWeight.w600, c: QC.red)
                    : QT.plex(12.5, c: QC.muted),
              ),
            ],
          );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label!, style: QT.plex(14, w: FontWeight.w600)),
        const SizedBox(height: 8),
        field,
      ],
    );
  }
}

/// Search box (white, radius 16, magnifier on the right).
class QSearchBox extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool readOnly;
  const QSearchBox({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onTap,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 50,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.border),
    ),
    child: Row(
      children: [
        QIcon(QI.search, size: 20, color: QC.muted),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onTap: onTap,
            readOnly: readOnly,
            style: QT.plex(15),
            cursorColor: QC.brown,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: hint,
              hintStyle: QT.plex(15, c: QC.faint),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Segmented tabs (tan track, white selected pill) used across list screens.
class QSegmented extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const QSegmented({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 46,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: QC.tan,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: i == index ? QC.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: i == index
                      ? [
                          BoxShadow(
                            color: QC.brownDark.withValues(alpha: 0.08),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  items[i],
                  style: QT.plex(
                    14,
                    w: i == index ? FontWeight.w700 : FontWeight.w500,
                    c: i == index ? QC.brown : QC.muted,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

void qToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(msg, style: QT.plex(14, c: QC.white)),
        backgroundColor: QC.text,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}
