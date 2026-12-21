import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Christmas look for a card (e.g. «آية اليوم» on the home), matching the
/// Christmas splash: its dark gradient, gold sparkles, a shooting star and
/// snowflakes — all still (no animation). Shown while the Christmas feast
/// theme is on (AppConfig.activeFeast).
class ChristmasCardDecor {
  ChristmasCardDecor._();

  /// The splash's gradient without its light gold end, so white text stays
  /// readable over the whole card.
  static const gradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF3A1208), Color(0xFF6E2A16), Color(0xFF9C4A22)],
    stops: [0, 0.55, 1],
  );

  /// The decorations, to put behind the card's content (fills the card).
  static Widget layer() => const IgnorePointer(child: _Decor());
}

class _Decor extends StatelessWidget {
  const _Decor();

  static const _gold = Color(0xFFF2C27A);
  static const _cream = Color(0xFFFFF6EA);

  // Snowflakes: (shape 1..5, x, y in -1..1 of the card, size, opacity) —
  // along the edges and corners, away from the verse text.
  static const _flakes = [
    (1, -0.97, -0.80, 18.0, 0.45),
    (3, -0.62, -1.02, 12.0, 0.35),
    (4, 0.30, -1.05, 10.0, 0.30),
    (2, 0.99, -0.20, 14.0, 0.35),
    (5, -1.02, 0.25, 11.0, 0.30),
    (3, 0.62, 1.04, 13.0, 0.35),
    (1, -0.15, 1.06, 10.0, 0.25),
    (4, 1.0, 0.85, 16.0, 0.40),
  ];

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // Faint gold circle, like the splash's top corner.
      Positioned(
        left: -60,
        top: -70,
        width: 170,
        height: 170,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFD4943A).withValues(alpha: 0.10),
            border: Border.all(color: _gold.withValues(alpha: 0.18)),
          ),
        ),
      ),
      // Shooting star, small, bottom-left corner (behind the content).
      const Positioned(
        left: 10,
        bottom: 34,
        width: 58,
        height: 40,
        child: Opacity(opacity: 0.55, child: _ShootingStar()),
      ),
      // Sparkles, in the gaps between the texts (top and bottom rows).
      const Align(
        alignment: Alignment(-0.08, -0.80),
        child: _Sparkle(size: 12, color: _gold),
      ),
      Align(
        alignment: const Alignment(0.02, 0.66),
        child: _Sparkle(size: 8, color: _cream.withValues(alpha: 0.7)),
      ),
      Align(
        alignment: const Alignment(-0.97, 0.08),
        child: _Sparkle(size: 7, color: _cream.withValues(alpha: 0.6)),
      ),
      for (final (shape, x, y, size, opacity) in _flakes)
        Align(
          alignment: Alignment(x, y),
          child: Opacity(
            opacity: opacity,
            child: SvgPicture.asset(
              'assets/svg/christmas/snowflake_$shape.svg',
              width: size,
              height: size,
            ),
          ),
        ),
    ],
  );
}

/// The splash's 4-point sparkle.
class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SparklePainter(color));
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, k = 0.12;
    final p = Path()
      ..moveTo(w / 2, 0)
      ..quadraticBezierTo(w / 2 + w * k, h / 2 - h * k, w, h / 2)
      ..quadraticBezierTo(w / 2 + w * k, h / 2 + h * k, w / 2, h)
      ..quadraticBezierTo(w / 2 - w * k, h / 2 + h * k, 0, h / 2)
      ..quadraticBezierTo(w / 2 - w * k, h / 2 - h * k, w / 2, 0)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}

class _ShootingStar extends StatelessWidget {
  const _ShootingStar();

  // From the Christmas splash design.
  static const _svg =
      '<svg width="144" height="98" viewBox="0 0 144 98" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M16.7 53.5L27 64.8L42.2 62.8L34.6 76.1L41.3 89.9L26.2 86.8L15.2 97.4L13.5 82.1L0 74.9L14 68.6L16.7 53.5Z" fill="#FFE9B3"/><path d="M18.7 60.4L23.9 68.8L36.5 66L27.9 75.2L35.8 86.2L24.6 83.9L18.2 90L17.4 79.2L7.6 76.4L16.7 71.9L18.7 60.4Z" fill="#FFD56E"/><path d="M143.3 12.5C143.3 12.5 64.8 26.7 26.8 64.6L26.7 64.6C26.8 64.6 26.8 64.6 26.8 64.6V64.6C26.9 64.3 27.3 63 28.1 60.9C33.2 49 53.9 11.5 116.6 0C116.6 0 116.6 0 116.6 0C115.6 0.6 79.7 22 87.7 19.1C120.1 7.3 143.3 12.5 143.3 12.5Z" fill="#FFD56E"/><path d="M116.6 0C116.6 0 116.6 0 116.6 0C55.8 19.2 27.8 63 26.8 64.6C26.8 64.6 26.7 64.6 26.7 64.6C26.8 64.6 26.8 64.6 26.8 64.6V64.6C27.2 63.3 27.7 62.1 28.1 60.9C33.2 49 53.9 11.5 116.6 0Z" fill="#FFE9B3"/></svg>';

  @override
  Widget build(BuildContext context) => SvgPicture.string(_svg);
}
