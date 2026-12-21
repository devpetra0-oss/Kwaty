import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Books whose pages are pictures (a scanned book: every page of the EPUB is
/// one image and no text).
///
/// epub.js handles those badly: it lays each picture out as text, splits a
/// tall page across two screens, and loads it all inside a WebView. So for
/// such a book the pictures are taken out of the EPUB once (next to the
/// file, in `{name}_pages/`) and shown as native pages, which open at once.
class EpubPages {
  EpubPages._();

  static const _done = '.done';

  /// The page pictures in reading order, or null when the book has text
  /// (then it's shown by the normal EPUB reader).
  static Future<List<File>?> of(File epub) async {
    final dir = pagesDir(epub);
    final ready = File(p.join(dir.path, _done));
    if (ready.existsSync()) {
      final names = ready.readAsLinesSync().where((l) => l.isNotEmpty);
      if (names.isEmpty) return null; // checked before: a text book
      return [for (final n in names) File(p.join(dir.path, n))];
    }
    final names = await compute(_extract, [epub.path, dir.path]);
    return names == null
        ? null
        : [for (final n in names) File(p.join(dir.path, n))];
  }

  static Directory pagesDir(File epub) =>
      Directory('${p.withoutExtension(epub.path)}_pages');

  /// Saved position of a picture book: `page:{index}`. An older position
  /// from epub.js (`epubcfi(/6/{2·(index+1)}!…)`) gives the same page.
  static String position(int index) => 'page:$index';

  static int pageOf(String? saved) {
    if (saved == null || saved.isEmpty) return 0;
    if (saved.startsWith('page:')) {
      return int.tryParse(saved.substring(5)) ?? 0;
    }
    final m = RegExp(r'epubcfi\(/6/(\d+)').firstMatch(saved);
    if (m == null) return 0;
    return (int.parse(m.group(1)!) ~/ 2 - 1).clamp(0, 1 << 20);
  }
}

/// [epubPath, outDir] → page file names (in outDir), or null for a text book.
/// Runs in an isolate.
@visibleForTesting
List<String>? extractPages(List<String> args) => _extract(args);

List<String>? _extract(List<String> args) {
  final out = Directory(args[1]);
  final done = File(p.join(out.path, EpubPages._done));
  final zip = ZipDecoder().decodeBytes(File(args[0]).readAsBytesSync());

  ArchiveFile? entry(String path) => zip.findFile(p.posix.normalize(path));
  List<String>? result;
  try {
    final container = String.fromCharCodes(
      entry('META-INF/container.xml')?.content ?? const <int>[],
    );
    final opfPath = RegExp(
      r'full-path="([^"]+)"',
    ).firstMatch(container)?.group(1);
    if (opfPath == null) return null;
    final opf = _utf(entry(opfPath)?.content);
    final base = p.posix.dirname(opfPath);

    // manifest id → href
    final hrefs = <String, String>{};
    for (final m in RegExp(r'<item\b[^>]*>').allMatches(opf)) {
      final tag = m.group(0)!;
      final id = RegExp(r'\bid="([^"]+)"').firstMatch(tag)?.group(1);
      final href = RegExp(r'\bhref="([^"]+)"').firstMatch(tag)?.group(1);
      if (id != null && href != null) hrefs[id] = Uri.decodeFull(href);
    }
    final spine = [
      for (final m in RegExp(
        r'<itemref\b[^>]*\bidref="([^"]+)"',
      ).allMatches(opf))
        m.group(1)!,
    ];
    if (spine.isEmpty) return null;

    final images = <String>[];
    for (final id in spine) {
      final href = hrefs[id];
      if (href == null) return null;
      final page = p.posix.normalize(p.posix.join(base, href));
      final html = _utf(entry(page)?.content);
      final img = _onlyImage(html);
      if (img == null) return null; // a page with text → a text book
      images.add(p.posix.normalize(p.posix.join(p.posix.dirname(page), img)));
    }

    out.createSync(recursive: true);
    final names = <String>[];
    for (var i = 0; i < images.length; i++) {
      final f = entry(images[i]);
      if (f == null) return null;
      final ext = p.posix.extension(images[i]).toLowerCase();
      final name = 'p${(i + 1).toString().padLeft(4, '0')}$ext';
      File(p.join(out.path, name)).writeAsBytesSync(f.content, flush: false);
      names.add(name);
    }
    result = names;
    return names;
  } catch (_) {
    result = null;
    return null;
  } finally {
    // Remember the answer either way (an empty list = a text book), so
    // the book is checked only once.
    try {
      out.createSync(recursive: true);
      done.writeAsStringSync((result ?? const []).join('\n'));
    } catch (_) {}
  }
}

String _utf(List<int>? bytes) {
  if (bytes == null) return '';
  try {
    return const Utf8Decoder(allowMalformed: true).convert(bytes);
  } catch (_) {
    return String.fromCharCodes(bytes);
  }
}

/// The picture's src when the page's body is just one picture, else null.
String? _onlyImage(String html) {
  final body =
      RegExp(
        r'<body\b[^>]*>([\s\S]*)</body>',
        caseSensitive: false,
      ).firstMatch(html)?.group(1) ??
      '';
  final srcs = [
    for (final m in RegExp(
      r'<img\b[^>]*\bsrc="([^"]+)"',
      caseSensitive: false,
    ).allMatches(body))
      m.group(1)!,
    for (final m in RegExp(
      r'<image\b[^>]*\b(?:xlink:)?href="([^"]+)"',
      caseSensitive: false,
    ).allMatches(body))
      m.group(1)!,
  ];
  if (srcs.length != 1) return null;
  final words = body
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'&[a-zA-Z#0-9]+;'), ' ')
      .trim();
  if (words.isNotEmpty) return null;
  return Uri.decodeFull(srcs.single);
}
