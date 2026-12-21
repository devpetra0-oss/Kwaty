import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'bible_api.dart';

/// A word found in a verse; [start]/[end] index the verse text.
class WordSpan {
  const WordSpan(this.start, this.end, this.word);
  final int start, end;
  final String word;
}

/// A word's meaning, from the API.
class WordMeaning {
  const WordMeaning(this.word, this.definition, this.source);
  final String word;
  final String definition;
  final String source; // e.g. «قاموس الكتاب المقدس» (may be empty)
}

/// The server has no meaning for this word.
class WordMeaningMissing implements Exception {
  const WordMeaningMissing();
}

/// Bundled assets/holy/bible-words.json, by app book id.
class _WordsFile {
  const _WordsFile(this.keys, this.chapters);
  final Map<int, String> keys; // app book id → book_key ("obadiah")
  final Map<int, Map<int, List<String>>> chapters; // id → chapter → words
}

/// Bible words that have a meaning: assets/holy/bible-words.json lists them
/// per chapter (66 books, in Bible order). The reader colours them; the
/// meaning is fetched from the API when one is tapped ([meaning]).
class VerseWords {
  VerseWords._();

  static const asset = 'assets/holy/bible-words.json';

  static Future<_WordsFile>? _loading;
  static _WordsFile? _file;

  /// Read once, then kept in memory (the value itself, so a later caller
  /// never waits on the first caller's future).
  static Future<_WordsFile> _load() {
    final f = _file;
    if (f != null) return Future.value(f);
    return _loading ??= rootBundle
        .loadString(asset)
        // ~660 KB of JSON: parsed off the UI thread, so opening the first
        // chapter doesn't hitch.
        .then((raw) => compute(_parse, raw))
        .catchError((Object _) => const _WordsFile({}, {}))
        .then((f) => _file = f);
  }

  /// Reads the file ahead of time (see [BibleDb.warmUp]).
  static Future<void> warmUp() => _load();

  /// The file's books are in Bible order: 39 OT (app ids 1–39), then 27 NT
  /// (app ids 49–75; 40–48 are the deuterocanonical books).
  static int appBookId(int index) => index < 39 ? index + 1 : index + 10;

  static _WordsFile _parse(String raw) {
    final books = (jsonDecode(raw) as Map<String, dynamic>)['books'] as List;
    final keys = <int, String>{};
    final chapters = <int, Map<int, List<String>>>{};
    for (var i = 0; i < books.length; i++) {
      final b = books[i] as Map;
      final id = appBookId(i);
      keys[id] = b['book_key'] as String;
      chapters[id] = {
        for (final c in (b['chapters'] as List).cast<Map>())
          c['chapter'] as int: [
            for (final w in (c['words'] as List).cast<String>())
              if (w.trim().isNotEmpty) w.trim(),
          ],
      };
    }
    return _WordsFile(keys, chapters);
  }

  /// The chapter's words (empty if none).
  static Future<List<String>> chapter(int bookId, int chapter) async =>
      (await _load()).chapters[bookId]?[chapter] ?? const [];

  /// The API's book key for an app book id ("genesis"), or null.
  static Future<String?> bookKey(int bookId) async =>
      (await _load()).keys[bookId];

  /// The API's verse id: "genesis-001-002".
  static String verseId(String bookKey, int chapter, int verse) =>
      '$bookKey-${_p3(chapter)}-${_p3(verse)}';
  static String _p3(int n) => n.toString().padLeft(3, '0');

  static final _letter = RegExp('[ء-يٱ-ۓً-ْٰـ]');
  static bool _isLetter(String s, int i) =>
      i >= 0 && i < s.length && _letter.hasMatch(s[i]);

  /// Where [words] occur in [text] as whole words (not inside a longer
  /// word), in order and not overlapping; a longer phrase wins over a word
  /// it contains (e.g. «يَوْمُ الرَّبِّ» over «الرَّبِّ»).
  static List<WordSpan> find(String text, List<String> words) {
    final hits = <WordSpan>[];
    for (final w in words) {
      for (var k = text.indexOf(w); k >= 0; k = text.indexOf(w, k + 1)) {
        if (_isLetter(text, k - 1) || _isLetter(text, k + w.length)) continue;
        hits.add(WordSpan(k, k + w.length, w));
      }
    }
    hits.sort(
      (a, b) => a.start != b.start
          ? a.start.compareTo(b.start)
          : (b.end - b.start).compareTo(a.end - a.start),
    );
    final out = <WordSpan>[];
    for (final h in hits) {
      if (out.isNotEmpty && h.start < out.last.end) continue;
      out.add(h);
    }
    return out;
  }

  /// Without tashkeel/tatweel, for comparing a word with the API's.
  static String bare(String s) => s.replaceAll(RegExp('[ً-ْٰـ]'), '').trim();

  // ─── Meaning (API) ─────────────────────────────────

  /// The meaning of [word] in [bookId] [chapter]:[verse]: the verse's
  /// words from `GET /bible/verses/{id}` (each with its definition), or
  /// `GET /bible/dictionary?key=` when a word has only its term_key.
  static Future<WordMeaning> meaning(
    int bookId,
    int chapter,
    int verse,
    String word,
  ) async {
    final ApiVerse v;
    try {
      v = await BibleApi.verse(bookId, chapter, verse);
    } on BibleApiNotFound {
      throw const WordMeaningMissing();
    }
    Map? w;
    for (final x in v.words) {
      if ('${x['word']}' == word) w = x; // same tashkeel first
    }
    w ??= v.words.where((x) => bare('${x['word']}') == bare(word)).firstOrNull;
    if (w == null) throw const WordMeaningMissing();

    var def = '${w['definition'] ?? ''}'.trim();
    final term = w['term_key'];
    if (def.isEmpty && term is String && term.isNotEmpty) {
      try {
        def = await BibleApi.definition(term);
      } on BibleApiNotFound {
        def = '';
      }
    }
    if (def.isEmpty) throw const WordMeaningMissing();
    return WordMeaning(word, def, '${w['source'] ?? ''}');
  }
}
