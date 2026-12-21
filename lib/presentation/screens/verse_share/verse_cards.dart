// Verse image templates — VerseCardStory / VerseCardCream / VerseCardPost /
// VerseCardNight artboards. Each template renders as a 9:16 story (360×640)
// or a square post (400×400) at native size; wrap in FittedBox to scale.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../design/q_kit.dart';

enum VerseCardTheme { maroon, cream, olive, night }

enum VerseCardFormat { story, post }

const kSampleVerse =
    'وإله كل نعمة الذي دعانا إلى مجده الأبدي في المسيح يسوع، بعدما تألمتم يسيرًا، هو يكملكم، ويثبتكم، ويقويكم، ويمكّنكم.';
const kSampleRef = '١ بطرس ٥ : ١٠';
const kSampleDate = '١٥ نوفمبر';

class _Palette {
  final Gradient bg;
  final Color bgCross;
  final Color pattern;
  final Color cross;
  final Color verse;
  final Color refFg;
  final Color refBg;
  final Color brand;
  final Color brandSub;
  final bool frame;
  const _Palette({
    required this.bg,
    required this.bgCross,
    required this.pattern,
    required this.cross,
    required this.verse,
    required this.refFg,
    required this.refBg,
    required this.brand,
    required this.brandSub,
    this.frame = false,
  });
}

/// CSS `linear-gradient(<deg>, …)` → Flutter alignment pair.
LinearGradient _cssLinear(double deg, List<Color> colors) {
  final r = deg * math.pi / 180;
  final dx = math.sin(r), dy = -math.cos(r);
  return LinearGradient(
    begin: Alignment(-dx, -dy),
    end: Alignment(dx, dy),
    colors: colors,
  );
}

/// Scales a circular gradient into the CSS ellipse `120% 80%`.
class _EllipseTransform extends GradientTransform {
  final Alignment center;
  const _EllipseTransform(this.center);
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = center.withinRect(bounds);
    final rx = bounds.width * 1.2, ry = bounds.height * 0.8;
    final base = bounds.shortestSide * 1.2; // RadialGradient radius below
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(rx / base, ry / base, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

_Palette _palette(VerseCardTheme t) {
  switch (t) {
    case VerseCardTheme.maroon:
      const center = Alignment(0, -0.3); // 50% 35%
      return _Palette(
        bg: RadialGradient(
          center: center,
          radius: 1.2,
          colors: [Color(0xFF7A3019), Color(0xFF45180A), Color(0xFF2A0D05)],
          stops: [0, 0.6, 1],
          transform: _EllipseTransform(center),
        ),
        bgCross: Color(0xFFFFFFFF),
        pattern: QC.gold,
        cross: QC.gold,
        verse: Color(0xFFFFF6EA),
        refFg: Color(0xFFF2C27A),
        refBg: Color(0x2ED4943A), // rgba(212,148,58,0.18)
        brand: Color(0xFFFFF6EA),
        brandSub: Color(0xB3FFF6EA), // 0.7
      );
    case VerseCardTheme.cream:
      return _Palette(
        bg: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFBF6EE), Color(0xFFF1E6D3)],
        ),
        bgCross: QC.brown,
        pattern: QC.gold,
        cross: QC.gold,
        verse: QC.text,
        refFg: QC.white,
        refBg: QC.brown,
        brand: QC.text,
        brandSub: QC.muted,
        frame: true,
      );
    case VerseCardTheme.olive:
      return _Palette(
        bg: _cssLinear(160, const [Color(0xFF5E8E2B), Color(0xFF3C6114)]),
        bgCross: const Color(0xFFFFFFFF),
        pattern: const Color(0xFFE9D9A6),
        cross: const Color(0xFFE9D9A6),
        verse: const Color(0xFFFFFFFF),
        refFg: const Color(0xFFFFFFFF),
        refBg: const Color(0x29FFFFFF), // 0.16
        brand: const Color(0xFFFFFFFF),
        brandSub: const Color(0xBFFFFFFF), // 0.75
      );
    case VerseCardTheme.night:
      return _Palette(
        bg: _cssLinear(170, const [Color(0xFF2B1A16), Color(0xFF140C0A)]),
        bgCross: QC.gold,
        pattern: QC.gold,
        cross: QC.gold,
        verse: const Color(0xFFF6EBDD),
        refFg: QC.gold,
        refBg: const Color(0x29D4943A), // 0.16
        brand: const Color(0xFFF6EBDD),
        brandSub: const Color(0xA6F6EBDD), // 0.65
      );
  }
}

/// One verse image. Native size: story 360×640, post 400×400.
class VerseCard extends StatelessWidget {
  final VerseCardTheme theme;
  final VerseCardFormat format;
  final String verse;
  final String reference;
  final String date;
  final bool showReference;
  final bool showLogo;
  final bool showDate;
  final String? userName;

  /// Line under the logo, e.g. "آية اليوم" or "من الكتاب المقدس".
  final String label;

  const VerseCard({
    super.key,
    this.theme = VerseCardTheme.maroon,
    this.format = VerseCardFormat.story,
    this.verse = kSampleVerse,
    this.reference = kSampleRef,
    this.date = kSampleDate,
    this.showReference = true,
    this.showLogo = true,
    this.showDate = true,
    this.userName,
    this.label = 'آية اليوم',
  });

  /// Long verses get a smaller font so the card never overflows.
  static double fitVerseSize(String verse, double base) {
    final n = verse.length;
    if (n <= 130) return base;
    if (n <= 200) return base * 0.88;
    if (n <= 280) return base * 0.78;
    if (n <= 380) return base * 0.68;
    return base * 0.6;
  }

  static Size nativeSize(VerseCardFormat f) =>
      f == VerseCardFormat.story ? const Size(360, 640) : const Size(400, 400);

  @override
  Widget build(BuildContext context) {
    final p = _palette(theme);
    final story = format == VerseCardFormat.story;
    final size = nativeSize(format);

    // Geometry from the artboards.
    final bgCross = story ? 342.0 : 380.0;
    final patternW = story ? 216.0 : 240.0;
    final patternTop = story ? 40.0 : 30.0;
    final patternBottom = story ? 82.0 : 66.0;
    final contentPad = story
        ? const EdgeInsets.fromLTRB(34, 0, 34, 40)
        : const EdgeInsets.fromLTRB(36, 0, 36, 24);
    final gap = story ? 20.0 : 14.0;
    final crossSize = story ? 34.0 : 28.0;
    final verseSize = fitVerseSize(verse, story ? 23.0 : 19.0);
    final brandBottom = story ? 34.0 : 26.0;

    final sub = <String>[
      label,
      if (showDate) date,
      if (userName != null && userName!.isNotEmpty) 'من $userName',
    ].join(' · ');

    Widget pattern() => Center(
      child: SizedBox(
        width: patternW,
        child: QPatternBar(color: p.pattern, opacity: 0.7),
      ),
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        width: size.width,
        height: size.height,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(gradient: p.bg),
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: QCross(size: bgCross, color: p.bgCross, opacity: 0.07),
              ),
            ),
            Positioned(top: patternTop, left: 0, right: 0, child: pattern()),
            Positioned(
              bottom: patternBottom,
              left: 0,
              right: 0,
              child: pattern(),
            ),
            if (p.frame) ...[
              Positioned.fill(
                left: 16,
                top: 16,
                right: 16,
                bottom: 16,
                child: Opacity(
                  opacity: 0.8,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: QC.gold, width: 1.5),
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                left: 22,
                top: 22,
                right: 22,
                bottom: 22,
                child: Opacity(
                  opacity: 0.6,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: QC.gold, width: 0.75),
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),
            ],
            Positioned.fill(
              child: Padding(
                padding: contentPad,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    QCross(size: crossSize, color: p.cross),
                    SizedBox(height: gap),
                    // scaleDown is a safety net for very long verses.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: size.width - contentPad.horizontal,
                          child: Text(
                            '«$verse»',
                            textAlign: TextAlign.center,
                            style: QT.amiri(
                              verseSize,
                              w: FontWeight.w700,
                              c: p.verse,
                              h: 1.9,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (showReference) ...[
                      SizedBox(height: gap),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: p.refBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(reference, style: QT.kufi(15, c: p.refFg)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: brandBottom,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (showLogo) ...[
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: QC.surface,
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 26,
                        height: 26,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showLogo)
                        Text(
                          'قوتي',
                          style: QT.kufi(
                            14,
                            w: FontWeight.w800,
                            c: p.brand,
                            h: 1.25,
                          ),
                        ),
                      Text(sub, style: QT.plex(10.5, c: p.brandSub, h: 1.25)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card scaled into a box of [width] (height follows the aspect ratio),
/// with rounded corners — used for thumbnails and previews.
class ScaledVerseCard extends StatelessWidget {
  final VerseCard card;
  final double width;
  final double radius;
  final List<BoxShadow>? shadow;
  final GlobalKey? captureKey;
  const ScaledVerseCard({
    super.key,
    required this.card,
    required this.width,
    this.radius = 18,
    this.shadow,
    this.captureKey,
  });

  @override
  Widget build(BuildContext context) {
    final s = VerseCard.nativeSize(card.format);
    final h = width * s.height / s.width;
    Widget inner = SizedBox(width: s.width, height: s.height, child: card);
    if (captureKey != null) {
      inner = RepaintBoundary(key: captureKey, child: inner);
    }
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: FittedBox(fit: BoxFit.contain, child: inner),
      ),
    );
  }
}
