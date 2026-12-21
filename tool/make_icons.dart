// Builds launcher-icon sources from assets/images/app_icon.png.
//   dart run tool/make_icons.dart [previewDir]
// Outputs:
//   assets/icon/foreground.png  adaptive foreground (1024², art at 72%)
//   assets/icon/ios.png         full-bleed square for iOS (no transparency)
//   assets/icon/monochrome.png  Android 13 themed icon (logo mark silhouette)
//   android/.../drawable-*/ic_stat_quwwati.png  white notification icon
import 'dart:io';
import 'package:image/image.dart' as img;

void main(List<String> args) {
  final src = img.decodePng(
    File('assets/images/app_icon.png').readAsBytesSync(),
  )!;

  // Background colour of the icon: the average of its light cream pixels.
  var rs = 0, gs = 0, bs = 0, n = 0;
  for (final p in src) {
    if (p.a < 255) continue;
    if (p.r + p.g + p.b < 3 * 225) continue;
    rs += p.r.toInt();
    gs += p.g.toInt();
    bs += p.b.toInt();
    n++;
  }
  final bg = img.ColorRgb8(rs ~/ n, gs ~/ n, bs ~/ n);
  final hex =
      '#${[bg.r, bg.g, bg.b].map((v) => v.toInt().toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
  stdout.writeln('background $hex');

  const size = 1024;
  img.Image scaled(int px) => img.copyResize(
    src,
    width: px,
    height: px,
    interpolation: img.Interpolation.cubic,
  );

  // Adaptive foreground: the icon's rounded square at 72% so its edges sit
  // just outside the launcher mask (72/108 of the canvas is visible).
  final fg = img.Image(width: size, height: size, numChannels: 4);
  final art = scaled((size * 0.72).round());
  img.compositeImage(
    fg,
    art,
    dstX: (size - art.width) ~/ 2,
    dstY: (size - art.height) ~/ 2,
  );
  File('assets/icon/foreground.png').writeAsBytesSync(img.encodePng(fg));

  // iOS: full-bleed (iOS rounds the corners itself), on the cream colour.
  final ios = img.Image(width: size, height: size, numChannels: 3);
  img.fill(ios, color: bg);
  final big = scaled((size * 1.1).round());
  img.compositeImage(
    ios,
    big,
    dstX: (size - big.width) ~/ 2,
    dstY: (size - big.height) ~/ 2,
  );
  File('assets/icon/ios.png').writeAsBytesSync(img.encodePng(ios));

  // Silhouette of the logo mark (cross + figure): white with the mark's alpha.
  final mark = img.decodePng(
    File('assets/images/logo_mark.png').readAsBytesSync(),
  )!;
  img.Image silhouette(img.Image m) {
    final out = img.Image(width: m.width, height: m.height, numChannels: 4);
    for (final p in m) {
      out.setPixelRgba(p.x, p.y, 255, 255, 255, p.a);
    }
    return out;
  }

  img.Image fitted(img.Image m, int box) {
    final k = box / (m.width > m.height ? m.width : m.height);
    return img.copyResize(
      m,
      width: (m.width * k).round(),
      height: (m.height * k).round(),
      interpolation: img.Interpolation.cubic,
    );
  }

  // Themed (monochrome) icon: mark inside the 66/108 safe zone.
  final mono = img.Image(width: size, height: size, numChannels: 4);
  final m1 = fitted(silhouette(mark), (size * 0.5).round());
  img.compositeImage(
    mono,
    m1,
    dstX: (size - m1.width) ~/ 2,
    dstY: (size - m1.height) ~/ 2,
  );
  File('assets/icon/monochrome.png').writeAsBytesSync(img.encodePng(mono));

  // Notification icon (24dp, white on transparent) for each density.
  const densities = {
    'mdpi': 24,
    'hdpi': 36,
    'xhdpi': 48,
    'xxhdpi': 72,
    'xxxhdpi': 96,
  };
  densities.forEach((d, px) {
    final canvas = img.Image(width: px, height: px, numChannels: 4);
    final m = fitted(silhouette(mark), (px * 0.92).round());
    img.compositeImage(
      canvas,
      m,
      dstX: (px - m.width) ~/ 2,
      dstY: (px - m.height) ~/ 2,
    );
    final dir = Directory('android/app/src/main/res/drawable-$d')
      ..createSync(recursive: true);
    File(
      '${dir.path}/ic_stat_quwwati.png',
    ).writeAsBytesSync(img.encodePng(canvas));
  });

  // Previews: what launchers show (visible area = centre 72/108).
  if (args.isNotEmpty) {
    final dir = args.first;
    final full = img.Image(width: size, height: size, numChannels: 4);
    img.fill(full, color: bg);
    img.compositeImage(full, fg);
    final crop = (size * 72 / 108).round();
    final o = (size - crop) ~/ 2;
    final visible = img.copyCrop(full, x: o, y: o, width: crop, height: crop);
    for (final shape in ['circle', 'squircle']) {
      final out = img.Image(width: crop, height: crop, numChannels: 4);
      final r = crop / 2;
      for (var y = 0; y < crop; y++) {
        for (var x = 0; x < crop; x++) {
          final dx = (x - r).abs() / r, dy = (y - r).abs() / r;
          final inside = shape == 'circle'
              ? dx * dx + dy * dy <= 1
              : dx * dx * dx * dx + dy * dy * dy * dy <= 1;
          if (inside) out.setPixel(x, y, visible.getPixel(x, y));
        }
      }
      File('$dir/preview_$shape.png').writeAsBytesSync(img.encodePng(out));
    }
  }
}
