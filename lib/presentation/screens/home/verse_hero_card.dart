import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design/q_kit.dart';

/// «آية اليوم» on the home, after the "وعد ربنا" design: the illustration
/// (cross, Bible and flowers, fading out on its right edge) on the left,
/// the verse on the right, gold sparkles and a leaf in the corner.
///
/// Only the pictures are images (assets/images: newyear_illustration,
/// leaf_corner; assets/icons: sparkle, heart_*, divider_line); the texts
/// are text, since the verse changes every day — the card grows with a
/// long verse and the illustration keeps filling its height.
class VerseHeroCard extends StatelessWidget {
  const VerseHeroCard({
    super.key,
    required this.verse,
    required this.reference,
    required this.onTap,
  });

  final String verse;
  final String reference;
  final VoidCallback onTap;

  // From the design's README.
  static const _bgArt = Color(0xFF792A13); // the illustration's side
  static const _bg = Color(0xFF6E2A12);
  static const _bgArtDark = Color(0xFF4E1A0C);
  static const _bgDark = Color(0xFF3E150A);
  static const _pillBg = Color(0xFFE9C48C);
  static const _pillText = Color(0xFF45180A);
  static const _text = Color(0xFFF7EBDD);
  static const _gold = Color(0xFFE8C48A);

  /// The illustration's share of the card's width.
  static const _artShare = 0.40;

  @override
  Widget build(BuildContext context) => QTap(
    onTap: onTap,
    radius: 24,
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final artW = w * _artShare;
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            // Dark mode: a deeper maroon with a thin border, still the main card.
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: QC.dark
                  ? const [_bgArtDark, _bgDark]
                  : const [_bgArt, _bg],
            ),
            border: QC.dark ? Border.all(color: const Color(0x40E07F5C)) : null,
          ),
          constraints: const BoxConstraints(minHeight: 190),
          child: Stack(
            children: [
              // The illustration: pinned bottom-left, as tall as the card
              // (cropped from the top and right if a long verse makes it
              // taller). Its right edge is faded here, so it stays soft
              // whatever the crop (the file's own fade gets cropped away).
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: artW + 24, // its faded edge runs under the text side
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Colors.white, Colors.white, Colors.transparent],
                    stops: [0, 0.62, 1],
                  ).createShader(r),
                  child: Image.asset(
                    'assets/images/newyear_illustration.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomLeft,
                  ),
                ),
              ),
              // Leaf in the bottom-right corner.
              Positioned(
                right: 0,
                bottom: 0,
                child: Image.asset('assets/images/leaf_corner.png', width: 34),
              ),
              // Sparkles, away from the texts.
              Positioned(left: artW - 6, top: 22, child: _sparkle(11)),
              Positioned(left: artW - 28, bottom: 96, child: _sparkle(8)),
              Positioned(right: 6, top: 56, child: _sparkle(7)),
              // The texts.
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: 16,
                  end: artW + 6,
                  top: 16,
                  bottom: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _pillBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'آية اليوم',
                            style: QT.kufi(12, c: _pillText),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // The swirl with a heart, running out of the pill.
                        Expanded(
                          child: SvgPicture.asset(
                            'assets/icons/heart_swirl_line.svg',
                            height: 16,
                            alignment: Alignment.centerRight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      verse,
                      textAlign: TextAlign.center,
                      style: QT.kufi(
                        14.5,
                        w: FontWeight.w600,
                        c: _text,
                        h: 1.75,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Reference between two lines.
                    Row(
                      children: [
                        Expanded(child: _line()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            reference,
                            style: QT.plex(12.5, c: _gold),
                          ),
                        ),
                        Expanded(child: _line()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'اقرأ وشارك',
                          style: QT.kufi(13.5, w: FontWeight.w600, c: _text),
                        ),
                        const SizedBox(width: 6),
                        SvgPicture.asset(
                          'assets/icons/heart_outline.svg',
                          width: 17,
                          height: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  static Widget _sparkle(double size) =>
      SvgPicture.asset('assets/icons/sparkle.svg', width: size, height: size);

  static Widget _line() => SvgPicture.asset(
    'assets/icons/divider_line.svg',
    height: 2,
    fit: BoxFit.fill,
  );
}
