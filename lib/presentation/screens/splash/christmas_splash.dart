import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import 'christmas_snow.dart';

/// The splash's look while the Christmas theme is on (from the app config).
/// Built from the design's HTML (a 390×844 frame): sizes are scaled by the
/// screen width, the text block hangs from the top, and the holy family
/// (with the arch, dots and star behind it) stands on the bottom.
///
/// Only the look: [SplashScreen] keeps the timing and the navigation, and
/// drives [progress] (the holy family's animation, 0..1).
class ChristmasSplashView extends StatelessWidget {
  const ChristmasSplashView({
    super.key,
    required this.family,
    required this.snow,
    required this.progress,
    required this.intro,
    required this.twinkle,
    required this.done,
    required this.reduceMotion,
  });

  static const familyAsset = 'assets/lottie/christmas/holy_family.json';

  /// The background's top colour (shown while the files load).
  static const top = Color(0xFF3A1208);

  static const _cream = Color(0xFFFFF6EA);
  static const _gold = Color(0xFFF2C27A);

  final LottieComposition? family; // plays once
  final List<ui.Image>? snow; // flake images (ChristmasSnow.preload)
  final Animation<double> progress;
  final Animation<double> intro; // the text's staggered fade-in, 0..1
  final Animation<double> twinkle; // the shooting star, loops 0..1
  final bool done;

  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final s = size.width / 390; // design px → screen px
    final figTop = size.height - 394 * s;

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.21, -1), // CSS 168deg
              end: Alignment(0.21, 1),
              colors: [
                top,
                Color(0xFF6E2A16),
                Color(0xFFA85A28),
                Color(0xFFD4943A),
              ],
              stops: [0, 0.46, 0.82, 1],
            ),
          ),
        ),
        // Circles & sparkles.
        Positioned(
          left: 0,
          top: 0,
          width: 390 * s,
          height: 844 * s,
          child: SvgPicture.string(_shapes),
        ),
        // Arch behind the figures (an ellipse running off the bottom).
        Positioned(
          left: 0,
          top: figTop - 22 * s,
          width: 390 * s,
          height: 576 * s,
          child: const CustomPaint(painter: _ArchPainter()),
        ),
        Positioned(
          left: 0,
          top: figTop - 36 * s,
          width: 390 * s,
          height: 409 * s,
          child: SvgPicture.string(_dots),
        ),
        // Shooting star.
        Positioned(
          left: 223.75 * s,
          top: figTop - 6.25 * s,
          width: 144 * s,
          height: 98 * s,
          child: AnimatedBuilder(
            animation: twinkle,
            builder: (_, child) {
              final k = Curves.easeInOut.transform(
                1 - (2 * twinkle.value - 1).abs(),
              );
              return Opacity(
                opacity: 1 - 0.15 * k,
                child: Transform.translate(
                  offset: Offset(-4 * s * k, 3 * s * k),
                  child: Transform.rotate(
                    angle: -3 * math.pi / 180 * k,
                    child: child,
                  ),
                ),
              );
            },
            child: SvgPicture.string(_star),
          ),
        ),
        // Mary with baby Jesus (from the right) and Joseph (from the left).
        if (family != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 394 * s,
            child: Lottie(
              composition: family,
              controller: progress,
              fit: BoxFit.fitWidth,
              frameRate: FrameRate.max,
            ),
          ),
        // Logo + greeting (the design's top 414 px). On a short screen the
        // block shrinks so it ends above the figures instead of over them.
        Positioned(
          left: 0,
          top: 0,
          width: 390 * s,
          height: 414 * s,
          child: Transform.scale(
            scale: ((figTop - 20 * s) / (414 * s)).clamp(0.6, 1.0),
            alignment: Alignment.topCenter,
            child: Stack(
              children: [
                Positioned(
                  left: 35 * s,
                  top: 148 * s,
                  width: 326 * s,
                  height: 266 * s,
                  child: _greeting(s),
                ),
                Positioned(
                  left: 32 * s,
                  top: 57 * s,
                  width: 326 * s,
                  height: 46 * s,
                  child: _footer(s),
                ),
              ],
            ),
          ),
        ),
        // Falling snow over everything.
        if (snow != null)
          IgnorePointer(
            child: ChristmasSnow(flakes: snow!, animate: !reduceMotion),
          ),
      ],
    );
  }

  /// Fades [child] in (and up 10 px) over 0.7 s, after [delayMs].
  Widget _fade(double s, int delayMs, Widget child) {
    const total = 1300.0;
    final a = CurvedAnimation(
      parent: intro,
      curve: Interval(
        delayMs / total,
        (delayMs + 700) / total,
        curve: Curves.easeOut,
      ),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value,
        child: Transform.translate(
          offset: Offset(0, 10 * s * (1 - a.value)),
          child: c,
        ),
      ),
      child: child,
    );
  }

  Widget _greeting(double s) {
    TextStyle style(double size, FontWeight w, Color c, [double? h]) =>
        TextStyle(
          fontFamily: 'Almarai',
          fontSize: size * s,
          fontWeight: w,
          color: c,
          height: h,
        );
    final date = style(13, FontWeight.w700, _gold);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          right: 0,
          top: 0,
          height: 30 * s,
          child: _fade(
            s,
            200,
            Container(
              padding: EdgeInsets.symmetric(horizontal: 15 * s),
              decoration: BoxDecoration(
                border: Border.all(color: _gold.withValues(alpha: 0.6)),
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('٢٩ كيهك', style: date),
                  SizedBox(width: 8 * s),
                  Container(
                    width: 4 * s,
                    height: 4 * s,
                    decoration: const BoxDecoration(
                      color: _gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: 8 * s),
                  Text('٧ يناير', style: date),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 43 * s,
          width: 326 * s,
          child: _fade(
            s,
            350,
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: const [
                    TextSpan(text: 'عيد ميلاد\n'),
                    TextSpan(
                      text: 'مجيد',
                      style: TextStyle(color: _gold),
                    ),
                  ],
                  style: style(
                    70,
                    FontWeight.w800,
                    _cream,
                    1.15,
                  ).copyWith(letterSpacing: -1 * s),
                ),
                textAlign: TextAlign.right,
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 216 * s,
          child: _fade(
            s,
            500,
            Container(
              width: 56 * s,
              height: 3 * s,
              decoration: BoxDecoration(
                color: _gold,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 232 * s,
          child: _fade(
            s,
            600,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'كل سنة وإنت في نوره',
                  style: style(
                    16,
                    FontWeight.w400,
                    _cream.withValues(alpha: 0.82),
                    34 / 16,
                  ),
                ),
                // "✦" (not in Almarai, so drawn).
                SizedBox(width: 6 * s),
                SvgPicture.string(_sparkle, width: 11 * s, height: 11 * s),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(double s) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        right: 0,
        top: 0,
        width: 46 * s,
        height: 46 * s,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFAF5EC),
            borderRadius: BorderRadius.circular(14 * s),
          ),
          alignment: Alignment.center,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10 * s),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 38 * s,
              height: 38 * s,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
      Positioned(
        right: 58 * s,
        top: 2 * s,
        child: Text(
          'قوتي',
          style: TextStyle(
            fontFamily: 'Almarai',
            fontSize: 16 * s,
            fontWeight: FontWeight.w800,
            color: _cream,
            height: 30 / 16,
          ),
        ),
      ),
      // Loading bar: fills from the right with the animation; full when done.
      Positioned(
        left: 0,
        top: 40.5 * s,
        width: 268 * s,
        height: 3 * s,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: ColoredBox(
            color: _cream.withValues(alpha: 0.25),
            child: AnimatedBuilder(
              animation: progress,
              builder: (_, _) => FractionallySizedBox(
                alignment: Alignment.centerRight,
                widthFactor: done ? 1 : progress.value.clamp(0.0, 1.0),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The arch: an ellipse (centre 200,288; radii 213×288) with a vertical
/// gradient, in a 390-wide frame; it runs past the screen's bottom.
class _ArchPainter extends CustomPainter {
  const _ArchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 390;
    final rect = Rect.fromLTRB(-13 * k, 0, 413 * k, 576 * k);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9C5024), Color(0xFF481E0C)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ArchPainter old) => false;
}

const _sparkle =
    '<svg viewBox="0 0 10 10" xmlns="http://www.w3.org/2000/svg"><path d="M5 0C5.4 3.6 6.4 4.6 10 5C6.4 5.4 5.4 6.4 5 10C4.6 6.4 3.6 5.4 0 5C3.6 4.6 4.6 3.6 5 0Z" fill="#FFF6EA" fill-opacity="0.82"/></svg>';

// SVGs copied from the design's HTML.
const _shapes =
    '<svg width="390" height="844" viewBox="0 0 390 844" fill="none" xmlns="http://www.w3.org/2000/svg"><path opacity="0.1" d="M40 220C122.8 220 190 152.8 190 70C190 -12.8 122.8 -80 40 -80C-42.8 -80 -110 -12.8 -110 70C-110 152.8 -42.8 220 40 220Z" fill="#D4943A"/><path opacity="0.2" d="M240 70C240 180.5 150.5 270 40 270C-70.5 270 -160 180.5 -160 70C-160 -40.5 -70.5 -130 40 -130C150.5 -130 240 -40.5 240 70Z" stroke="#F2C27A"/><path opacity="0.1" d="M380 990C473.9 990 550 913.9 550 820C550 726.1 473.9 650 380 650C286.1 650 210 726.1 210 820C210 913.9 286.1 990 380 990Z" fill="#F2C27A"/><path d="M55 345C58.1 367.9 58.1 367.9 81 371C58.1 374.1 58.1 374.1 55 397C51.9 374.1 51.9 374.1 29 371C51.9 367.9 51.9 367.9 55 345Z" fill="#F2C27A"/><path opacity="0.9" d="M324 199C325.1 206.9 325.1 206.9 333 208C325.1 209.1 325.1 209.1 324 217C322.9 209.1 322.9 209.1 315 208C322.9 206.9 322.9 206.9 324 199Z" fill="#FFF6EA"/><path opacity="0.7" d="M252 111C252.8 117.2 252.8 117.2 259 118C252.8 118.8 252.8 118.8 252 125C251.2 118.8 251.2 118.8 245 118C251.2 117.2 251.2 117.2 252 111Z" fill="#FFF6EA"/><path opacity="0.9" d="M106 171C107.7 183.3 107.7 183.3 120 185C107.7 186.7 107.7 186.7 106 199C104.3 186.7 104.3 186.7 92 185C104.3 183.3 104.3 183.3 106 171Z" stroke-width="1.5" stroke="#F2C27A"/><path opacity="0.8" d="M60 245C60.6 249.4 60.6 249.4 65 250C60.6 250.6 60.6 250.6 60 255C59.4 250.6 59.4 250.6 55 250C59.4 249.4 59.4 249.4 60 245Z" fill="#FFF6EA"/><path opacity="0.5" d="M70 688C71.4 698.6 71.4 698.6 82 700C71.4 701.4 71.4 701.4 70 712C68.6 701.4 68.6 701.4 58 700C68.6 698.6 68.6 698.6 70 688Z" stroke-width="1.5" stroke="#FFF6EA"/><path opacity="0.8" d="M120 594C120.7 599.3 120.7 599.3 126 600C120.7 600.7 120.7 600.7 120 606C119.3 600.7 119.3 600.7 114 600C119.3 599.3 119.3 599.3 120 594Z" fill="#F2C27A"/><path opacity="0.7" d="M352 555C352.6 559.4 352.6 559.4 357 560C352.6 560.6 352.6 560.6 352 565C351.4 560.6 351.4 560.6 347 560C351.4 559.4 351.4 559.4 352 555Z" fill="#FFF6EA"/></svg>';

const _dots =
    '<svg width="390" height="409" viewBox="0 0 390 409" fill="#4F220F" xmlns="http://www.w3.org/2000/svg"><circle cx="328.7" cy="101.5" r="2.25"/><circle cx="154.8" cy="46" r="2.25"/><circle cx="200.3" cy="103.8" r="2.25"/><circle cx="55.4" cy="52.8" r="2.25"/><circle cx="366.2" cy="2.3" r="2.25"/><circle cx="8.4" cy="19.7" r="2.25"/><circle cx="8.4" cy="183.9" r="2.25"/><circle cx="384.8" cy="189.5" r="2.25"/></svg>';

const _star =
    '<svg width="144" height="98" viewBox="0 0 144 98" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M16.7 53.5L27 64.8L42.2 62.8L34.6 76.1L41.3 89.9L26.2 86.8L15.2 97.4L13.5 82.1L0 74.9L14 68.6L16.7 53.5Z" fill="#FFE9B3"/><path d="M18.7 60.4L23.9 68.8L36.5 66L27.9 75.2L35.8 86.2L24.6 83.9L18.2 90L17.4 79.2L7.6 76.4L16.7 71.9L18.7 60.4Z" fill="#FFD56E"/><path d="M143.3 12.5C143.3 12.5 64.8 26.7 26.8 64.6L26.7 64.6C26.8 64.6 26.8 64.6 26.8 64.6V64.6C26.9 64.3 27.3 63 28.1 60.9C33.2 49 53.9 11.5 116.6 0C116.6 0 116.6 0 116.6 0C115.6 0.6 79.7 22 87.7 19.1C120.1 7.3 143.3 12.5 143.3 12.5Z" fill="#FFD56E"/><path d="M116.6 0C116.6 0 116.6 0 116.6 0C55.8 19.2 27.8 63 26.8 64.6C26.8 64.6 26.7 64.6 26.7 64.6C26.8 64.6 26.8 64.6 26.8 64.6V64.6C27.2 63.3 27.7 62.1 28.1 60.9C33.2 49 53.9 11.5 116.6 0Z" fill="#FFE9B3"/></svg>';
