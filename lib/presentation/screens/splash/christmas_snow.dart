import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

part 'christmas_snow.g.dart';

/// The Christmas falling snow — the same motion as snow_falling.json (its
/// 42 flakes' keyframes, in christmas_snow.g.dart), but cheap to draw.
///
/// The Lottie redrew 42 detailed vector flakes from scratch every frame, so
/// the snow stuttered whenever the app did anything else on the splash.
/// Here each of the 5 flake shapes is drawn once into an image ([preload]),
/// and a frame only places 42 small images.
class ChristmasSnow extends StatefulWidget {
  const ChristmasSnow({super.key, required this.flakes, this.animate = true});

  /// The 5 flake images from [preload].
  final List<ui.Image> flakes;
  final bool animate;

  static const _svgs = [
    'assets/svg/christmas/snowflake_1.svg',
    'assets/svg/christmas/snowflake_2.svg',
    'assets/svg/christmas/snowflake_3.svg',
    'assets/svg/christmas/snowflake_4.svg',
    'assets/svg/christmas/snowflake_5.svg',
  ];

  /// Draws each flake shape once (white, [px] square), before the splash
  /// shows. Null if they can't be loaded (the splash then has no snow).
  static Future<List<ui.Image>?> preload({int px = 128}) async {
    try {
      return await Future.wait([
        for (final path in _svgs)
          vg.loadPicture(SvgAssetLoader(path), null).then((info) {
            final rec = ui.PictureRecorder();
            Canvas(rec)
              ..scale(px / info.size.width, px / info.size.height)
              ..drawPicture(info.picture);
            info.picture.dispose();
            final pic = rec.endRecording();
            final img = pic.toImageSync(px, px);
            pic.dispose();
            return img;
          }),
      ]);
    } catch (_) {
      return null;
    }
  }

  @override
  State<ChristmasSnow> createState() => _ChristmasSnowState();
}

class _ChristmasSnowState extends State<ChristmasSnow>
    with SingleTickerProviderStateMixin {
  // One loop of the file: 300 frames at 30 fps.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _loop.repeat();
  }

  @override
  void didUpdateWidget(ChristmasSnow old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_loop.isAnimating) _loop.repeat();
    if (!widget.animate) _loop.stop();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SnowPainter(widget.flakes, _loop),
    ),
  );
}

class _Flake {
  const _Flake(this.shape, this.opacity, this.scale, this.r, this.x, this.y);
  final int shape; // 0..4
  final double opacity;
  final num scale; // % of the 100 px flake
  final List<List<num>> r; // [frame, degrees] (linear)
  final List<List<num>> x; // [frame, x] (eased sway)
  final List<List<num>> y; // [frame, y, hold] (linear fall; hold = jump)
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.images, this.loop) : super(repaint: loop);

  final List<ui.Image> images;
  final Animation<double> loop;

  // The sway's ease in the file: cubic-bezier(.45, 0, .55, 1).
  static const _sway = Cubic(0.45, 0, 0.55, 1);

  /// The value at frame [t] of keyframes [k] ([frame, value, hold?]).
  static double _at(List<List<num>> k, double t, [Curve? ease]) {
    if (k.length == 1 || t <= k.first[0]) return k.first[1].toDouble();
    for (var i = 0; i < k.length - 1; i++) {
      final a = k[i], b = k[i + 1];
      if (t >= b[0]) continue;
      if (a.length > 2 && a[2] == 1) return a[1].toDouble(); // hold
      var f = (t - a[0]) / (b[0] - a[0]);
      if (ease != null) f = ease.transform(f.clamp(0.0, 1.0));
      return a[1] + (b[1] - a[1]) * f;
    }
    return k.last[1].toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Like the Lottie's BoxFit.cover of its 390×844 frame.
    final c = math.max(size.width / 390, size.height / 844);
    final ox = (size.width - 390 * c) / 2;
    final oy = (size.height - 844 * c) / 2;
    final t = loop.value * 300; // frame
    final paint = Paint()..filterQuality = FilterQuality.medium;

    for (final f in _flakes) {
      final img = images[f.shape];
      final d = f.scale * c; // 100 px × scale%
      paint.color = Color.fromRGBO(255, 255, 255, f.opacity);
      canvas
        ..save()
        ..translate(ox + _at(f.x, t, _sway) * c, oy + _at(f.y, t) * c)
        ..rotate(_at(f.r, t) * math.pi / 180);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: d, height: d),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.images != images;
}
