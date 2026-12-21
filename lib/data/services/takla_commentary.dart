import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'api_log.dart';

part 'takla_books.g.dart';

/// Commentators on st-takla.org whose pages mark every verse with
/// `<a name="N">` (so a single verse's commentary can be cut out).
enum TaklaAuthor {
  malaty('القمص تادرس يعقوب ملطي', 'ملطي'),
  fekry('القمص أنطونيوس فكري', 'فكري');

  const TaklaAuthor(this.fullName, this.shortName);
  final String fullName;
  final String shortName;
}

enum TaklaParagraphKind { verse, heading, body, attribution }

class TaklaParagraph {
  final String text;
  final TaklaParagraphKind kind;
  const TaklaParagraph(this.text, this.kind);
}

class TaklaCommentary {
  final TaklaAuthor author;
  final Uri pageUrl; // the chapter page (with #verse)

  /// The verse whose section was found; may be lower than the requested one
  /// when the commentator explains several verses together.
  final int fromVerse;
  final List<TaklaParagraph> paragraphs;
  const TaklaCommentary(
    this.author,
    this.pageUrl,
    this.fromVerse,
    this.paragraphs,
  );
}

class TaklaException implements Exception {
  final String message;
  const TaklaException(this.message);
  @override
  String toString() => message;
}

/// Verse commentary from st-takla.org («موقع الأنبا تكلا هيمانوت»).
///
/// The chapter page is downloaded (windows-1256), cached on the phone for
/// 30 days, and the part about the requested verse is extracted as plain
/// paragraphs. The book/chapter map (`takla_books.g.dart`) was generated
/// from the commentators' index pages.
class TaklaCommentaryService {
  TaklaCommentaryService({http.Client? client})
    : _client = client ?? http.Client();
  final http.Client _client;

  static const _base = 'https://st-takla.org/pub_Bible-Interpretations/';
  static const _cacheDays = 30;

  /// Tests: read pages from here instead of the network/cache.
  static Future<String> Function(Uri url)? pageOverride;

  static Map<int, (String, int, int)> _books(TaklaAuthor a) =>
      a == TaklaAuthor.malaty ? _malatyBooks : _fekryBooks;

  /// Whether [author] has a page for this chapter.
  static bool has(TaklaAuthor author, int bookId, int chapter) {
    final b = _books(author)[bookId];
    return b != null && chapter >= 1 && chapter <= b.$3;
  }

  /// Commentators that cover this chapter, Malaty first.
  static List<TaklaAuthor> authorsFor(int bookId, int chapter) => [
    for (final a in TaklaAuthor.values)
      if (has(a, bookId, chapter)) a,
  ];

  /// Chapter page URL (Psalm 119 is split into 22 pages of 8 verses).
  static Uri? chapterUrl(TaklaAuthor a, int bookId, int chapter, int verse) {
    final b = _books(a)[bookId];
    if (b == null || chapter < 1 || chapter > b.$3) return null;
    final (prefix, pad, _) = b;
    var file = '${prefix}__01-Chapter-${'$chapter'.padLeft(pad, '0')}';
    if (bookId == 19 && chapter == 119) {
      final part = ((verse.clamp(1, 176) - 1) ~/ 8) + 1;
      file += '-${'$part'.padLeft(2, '0')}';
    }
    return Uri.parse('$_base$file.html');
  }

  Future<TaklaCommentary> verse(
    TaklaAuthor author,
    int bookId,
    int chapter,
    int verse,
  ) async {
    final url = chapterUrl(author, bookId, chapter, verse);
    if (url == null) {
      throw const TaklaException('مفيش تفسير للأصحاح ده عند المفسّر ده');
    }
    final html = await _page(url);
    final r = extract(html, verse);
    if (r == null || r.$2.isEmpty) {
      throw const TaklaException('مقدرناش نلاقي تفسير الآية دي في الصفحة');
    }
    return TaklaCommentary(
      author,
      url.replace(fragment: '${r.$1}'),
      r.$1,
      r.$2,
    );
  }

  // ─── Download + cache ─────────────────────────────

  Future<String> _page(Uri url) async {
    final override = pageOverride;
    if (override != null) return override(url);

    File? cache;
    try {
      final dir = await getApplicationCacheDirectory();
      final name = base64Url.encode(utf8.encode(url.path)).replaceAll('=', '');
      cache = File(p.join(dir.path, 'takla', '$name.html'));
      if (cache.existsSync() &&
          DateTime.now().difference(cache.lastModifiedSync()).inDays <
              _cacheDays) {
        return cache.readAsStringSync();
      }
    } catch (_) {
      cache = null;
    }

    final id = ApiLog.request('GET', url, const {}, null);
    final sw = Stopwatch()..start();
    http.Response res;
    try {
      res = await _client
          .get(url, headers: {'User-Agent': 'Mozilla/5.0 (Quwwati app)'})
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      ApiLog.failure(id, 'GET', url, sw.elapsed, e);
      // Offline: an old cached copy is better than nothing.
      if (cache != null && cache.existsSync()) return cache.readAsStringSync();
      throw const TaklaException('مفيش اتصال بالنت، اتأكد وجرّب تاني');
    }
    if (res.statusCode != 200) {
      ApiLog.failure(id, 'GET', url, sw.elapsed, 'HTTP ${res.statusCode}');
      throw const TaklaException('صفحة التفسير مش متاحة دلوقتي');
    }
    ApiLog.done(
      id,
      'GET',
      url,
      sw.elapsed,
      '${res.statusCode} html, ${res.bodyBytes.length} bytes',
    );
    final html = decodePage(res.bodyBytes, res.headers['content-type']);
    try {
      cache?.parent.createSync(recursive: true);
      cache?.writeAsStringSync(html);
    } catch (_) {}
    return html;
  }

  /// st-takla pages are windows-1256; some newer ones are UTF-8.
  static String decodePage(List<int> bytes, [String? contentType]) {
    final head = latin1.decode(bytes.take(2048).toList()).toLowerCase();
    final isUtf8 =
        (contentType ?? '').toLowerCase().contains('utf-8') ||
        head.contains('charset=utf-8');
    if (isUtf8) return utf8.decode(bytes, allowMalformed: true);
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.writeCharCode(b < 0x80 ? b : _cp1256High[b - 0x80]);
    }
    return sb.toString();
  }

  // ─── Extraction ───────────────────────────────────

  static final _anchorRe = RegExp(r'<a\s+name="(\d+)"', caseSensitive: false);
  static final _endRe = RegExp(
    r'<div\s+id="?ftn|<div\s+align="center"|class="toccolours|<hr[\s>/]|</body|--divider',
    caseSensitive: false,
  );

  /// Cuts the section about [verse] out of a chapter page.
  /// Returns (first verse of the section, paragraphs) or null.
  static (int, List<TaklaParagraph>)? extract(String html, int verse) {
    final lower = html.toLowerCase();
    final anchors = [
      for (final m in _anchorRe.allMatches(html))
        (int.parse(m.group(1)!), m.start),
    ];
    if (anchors.isEmpty) return null;

    // The verse's own anchor, else the closest earlier one (sections that
    // explain several verses together).
    (int, int)? chosen;
    for (final a in anchors) {
      if (a.$1 == verse) {
        chosen = a;
        break;
      }
    }
    if (chosen == null) {
      for (final a in anchors) {
        if (a.$1 < verse && (chosen == null || a.$1 > chosen.$1)) chosen = a;
      }
    }
    if (chosen == null) return null;

    int paraStart(int pos) {
      final a = lower.lastIndexOf('<p ', pos);
      final b = lower.lastIndexOf('<p>', pos);
      final s = a > b ? a : b;
      return s < 0 ? pos : s;
    }

    var start = paraStart(chosen.$2);
    // Anchor inside a section heading (<h2><a name="18">…</h2>): the
    // section starts right after the heading.
    final hOpen = RegExp(
      r'<h[1-6][\s>]',
    ).allMatches(lower.substring(0, chosen.$2));
    if (hOpen.isNotEmpty) {
      final h = hOpen.last.start;
      final closed = RegExp(r'</h[1-6]>').firstMatch(lower.substring(h));
      if (closed != null && h + closed.end > chosen.$2) {
        start = h + closed.end;
      }
    }
    // Where the following sections start (next anchors in other paragraphs).
    final boundaries = <int>[];
    for (final a in anchors) {
      if (a.$2 <= chosen.$2) continue;
      final ps = paraStart(a.$2);
      if (ps > start && (boundaries.isEmpty || ps > boundaries.last)) {
        boundaries.add(ps);
      }
    }
    final stop = _endRe.firstMatch(lower.substring(start + 2));
    final hardEnd = stop == null ? html.length : start + 2 + stop.start;

    // Some commentators quote a verse and explain it after the next one:
    // when the section is only the quote, take up to 2 more sections.
    List<TaklaParagraph> paragraphs = const [];
    for (var take = 0; take < 3; take++) {
      var end = take < boundaries.length ? boundaries[take] : html.length;
      if (end > hardEnd) end = hardEnd;
      paragraphs = toParagraphs(html.substring(start, end));
      final bodyWords = paragraphs
          .where((p) => p.kind == TaklaParagraphKind.body)
          .fold<int>(0, (n, p) => n + p.text.split(' ').length);
      if (bodyWords >= 25 || end >= hardEnd) break;
    }
    return paragraphs.isEmpty ? null : (chosen.$1, paragraphs);
  }

  static final _dropBlocks = RegExp(
    r'<(script|style|table|sup)[\s\S]*?</\1>',
    caseSensitive: false,
  );

  /// HTML fragment → paragraphs (verse quotes in bold, saints' names that
  /// the page aligns to the end, and plain commentary).
  static List<TaklaParagraph> toParagraphs(String fragment) {
    final clean = fragment.replaceAll(_dropBlocks, ' ');
    final out = <TaklaParagraph>[];
    for (final chunk in clean.split(
      RegExp(r'</p\s*>|</h[1-6]\s*>|</li\s*>', caseSensitive: false),
    )) {
      final text = _text(chunk);
      if (text.isEmpty || _isNoise(text)) continue;
      final lowerChunk = chunk.toLowerCase();
      TaklaParagraphKind kind;
      if (RegExp(r'<h[1-6][\s>]').hasMatch(lowerChunk)) {
        kind = TaklaParagraphKind.heading;
      } else if (lowerChunk.contains('text-align:left') ||
          lowerChunk.contains('text-align: left')) {
        kind = TaklaParagraphKind.attribution;
      } else {
        final boldLen = RegExp(r'<b[\s>][\s\S]*?</b>', caseSensitive: false)
            .allMatches(chunk)
            .map((m) => _text(m.group(0)!).length)
            .fold<int>(0, (a, b) => a + b);
        kind = boldLen >= text.length * 0.7
            ? TaklaParagraphKind.verse
            : TaklaParagraphKind.body;
      }
      // Malaty quotes one verse over several short bold lines: join them.
      if (kind == TaklaParagraphKind.verse &&
          out.isNotEmpty &&
          out.last.kind == TaklaParagraphKind.verse) {
        out[out.length - 1] = TaklaParagraph(
          '${out.last.text} $text',
          TaklaParagraphKind.verse,
        );
      } else {
        out.add(TaklaParagraph(text, kind));
      }
    }
    return out;
  }

  static bool _isNoise(String t) =>
      t.contains('St-Takla.org') ||
      t.startsWith('صورة في موقع') ||
      t == '*' ||
      RegExp(r'^[\s\*\-–—.]+$').hasMatch(t);

  static String _text(String html) {
    var s = html
        .replaceAll(RegExp(r'[\r\n]+'), ' ') // source line breaks are spaces
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '');
    s = decodeEntities(s);
    return s
        .replaceAll(RegExp(r'[ \t \r]+'), ' ')
        .replaceAll(RegExp(r' *\n *'), '\n')
        .replaceAll(RegExp(r'\n{2,}'), '\n')
        .trim();
  }

  static const _named = {
    'quot': '"',
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'nbsp': ' ',
    'laquo': '«',
    'raquo': '»',
    'ndash': '–',
    'mdash': '—',
    'hellip': '…',
    'rlm': '',
    'lrm': '',
    'zwnj': '',
    'zwj': '',
  };

  static String decodeEntities(String s) =>
      s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
        final e = m.group(1)!;
        if (e.startsWith('#x') || e.startsWith('#X')) {
          return String.fromCharCode(int.parse(e.substring(2), radix: 16));
        }
        if (e.startsWith('#')) {
          return String.fromCharCode(int.parse(e.substring(1)));
        }
        return _named[e.toLowerCase()] ?? m.group(0)!;
      });
}
