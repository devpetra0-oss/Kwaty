import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/constants/endpoints.dart';
import 'verse_words.dart';

/// The server doesn't have it (yet): a book not imported, a missing verse.
class BibleApiNotFound implements Exception {
  const BibleApiNotFound();
}

/// One note of a verse's commentary (may explain several verses together).
class ApiCommentary {
  const ApiCommentary(this.fromVerse, this.toVerse, this.label, this.text);
  final int fromVerse, toVerse;
  final String label; // "1-9"
  final String text;
}

/// The part of the chapter a verse is in, with its meditation.
class ApiSection {
  const ApiSection(this.title, this.fromVerse, this.toVerse, this.meditation);
  final String title;
  final int fromVerse, toVerse;
  final String meditation; // «تأمل» (may be empty)
}

/// `GET /bible/verses/{id}`: a verse with its words, commentary and section.
class ApiVerse {
  const ApiVerse(this.words, this.commentary, this.section);
  final List<Map> words; // {word, start_pos, end_pos, term_key, definition}
  final List<ApiCommentary> commentary;
  final ApiSection? section;

  factory ApiVerse.fromJson(Map d) => ApiVerse(
    ((d['words'] as List?) ?? const []).whereType<Map>().toList(),
    [
      for (final c in ((d['commentary'] as List?) ?? const []).whereType<Map>())
        if ('${c['text'] ?? ''}'.trim().isNotEmpty)
          ApiCommentary(
            _int(c['from_verse']),
            _int(c['to_verse']),
            '${c['verses_label'] ?? ''}',
            '${c['text']}'.trim(),
          ),
    ],
    d['section'] is Map
        ? ApiSection(
            '${d['section']['title'] ?? ''}'.trim(),
            _int(d['section']['from_verse']),
            _int(d['section']['to_verse']),
            '${d['section']['meditation'] ?? ''}'.trim(),
          )
        : null,
  );
}

/// `GET /bible/books/{key}`: who wrote the book's commentary.
class ApiCommentaryInfo {
  const ApiCommentaryInfo(this.title, this.author, this.source);
  final String title; // «تفسير سفر التكوين»
  final String author;
  final String source; // a site
}

int _int(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;

/// The Bible API (public): commentary, word meanings, sections. The text
/// itself stays bundled (assets/db/bible.db). Answers are kept in memory, so
/// the word sheet and «تفسير الآية» of one verse share one request.
class BibleApi {
  BibleApi._();

  /// Tests replace the network call.
  static http.Client? clientOverride;

  static final _done = <String, Map>{}; // answers
  static final _pending = <String, Future<Map>>{}; // requests in flight

  /// Each path is fetched once; a failure isn't kept (the next tap tries
  /// again).
  static Future<Map> _get(String path, [Map<String, String>? q]) {
    final key = q == null ? path : '$path?${Uri(queryParameters: q).query}';
    final done = _done[key];
    if (done != null) return Future.value(done);
    return _pending.putIfAbsent(
      key,
      () =>
          _fetch(path, q).then((d) => _done[key] = d)
          // A block, not `=>`: remove() returns this very future, and
          // whenComplete would wait on it forever.
          .whenComplete(() {
            _pending.remove(key);
          }),
    );
  }

  static Future<Map> _fetch(String path, Map<String, String>? q) async {
    final uri = Uri.parse(
      '${Endpoints.baseUrl}$path',
    ).replace(queryParameters: q);
    final client = clientOverride ?? http.Client();
    try {
      final r = await client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 404) throw const BibleApiNotFound();
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return (j is Map && j['data'] is Map ? j['data'] : j) as Map;
    } finally {
      if (clientOverride == null) client.close();
    }
  }

  /// Forget everything fetched (tests).
  static void clear() {
    _done.clear();
    _pending.clear();
  }

  /// [bookId] [chapter]:[verse] from the server. Throws [BibleApiNotFound]
  /// if the book isn't there (yet).
  static Future<ApiVerse> verse(int bookId, int chapter, int verse) async {
    final key = await VerseWords.bookKey(bookId);
    if (key == null) throw const BibleApiNotFound();
    final d = await _get(
      Endpoints.bibleVerse(VerseWords.verseId(key, chapter, verse)),
    );
    return ApiVerse.fromJson(d);
  }

  /// The book's commentary title and author (null if unknown).
  static Future<ApiCommentaryInfo?> commentaryInfo(int bookId) async {
    final key = await VerseWords.bookKey(bookId);
    if (key == null) return null;
    final c = (await _get(Endpoints.bibleBook(key)))['commentary'];
    if (c is! Map) return null;
    return ApiCommentaryInfo(
      '${c['title'] ?? ''}'.trim(),
      '${c['author'] ?? ''}'.trim(),
      '${c['source'] ?? ''}'.trim(),
    );
  }

  /// `GET /bible/dictionary?key=`: a term's definition ('' if none).
  static Future<String> definition(String termKey) async =>
      '${(await _get(Endpoints.bibleDictionary, {'key': termKey}))['definition'] ?? ''}'
          .trim();
}
