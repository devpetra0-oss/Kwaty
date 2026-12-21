import 'dart:convert';

import 'package:flutter/services.dart';
import 'bible_db.dart';
import 'takla_commentary.dart' show TaklaParagraph, TaklaParagraphKind;

/// A book shipped in assets/holy/ with its text and a verse-by-verse
/// commentary (e.g. سفر طوبيا, not in bible.db and not on st-takla.org).
/// The reader shows its text, and «تفسير الآية» takes the commentary from
/// here instead of st-takla.org.
///
/// File layout: {work, author, source, chapters: [{chapter, sections:
/// [{title, verses: [{verse, text}], commentary: [{verses: [..], text}]}]}]}
class BundledBook {
  BundledBook._(this.work, this.author, this.source, this._chapters);

  /// App book id → its file. Add a book here to bundle it.
  static const _files = {40: 'assets/holy/tobit_commentary.json'}; // طوبيا

  static bool has(int bookId) => _files.containsKey(bookId);

  static final _loaded = <int, Future<BundledBook>>{};

  /// Read once, then kept in memory.
  static Future<BundledBook> load(int bookId) =>
      _loaded.putIfAbsent(bookId, () async {
        final raw = await rootBundle.loadString(_files[bookId]!);
        return BundledBook._parse(
          bookId,
          jsonDecode(raw) as Map<String, dynamic>,
        );
      });

  final String work; // «تفسير سفر طوبيا»
  final String author; // the commentators
  final String source; // where the commentary comes from (a site)
  final Map<int, List<_Section>> _chapters;

  static BundledBook _parse(int bookId, Map<String, dynamic> j) {
    final chapters = <int, List<_Section>>{};
    for (final c in (j['chapters'] as List).cast<Map<String, dynamic>>()) {
      final n = c['chapter'] as int;
      chapters[n] = [
        for (final s in (c['sections'] as List).cast<Map<String, dynamic>>())
          _Section(
            s['title'] as String? ?? '',
            [
              for (final v in (s['verses'] as List).cast<Map>())
                BibleVerse(
                  bookId,
                  n,
                  v['verse'] as int,
                  null,
                  (v['text'] as String).trim(),
                ),
            ],
            [
              for (final m in (s['commentary'] as List).cast<Map>())
                ((m['verses'] as List).cast<int>(), m['text'] as String),
            ],
          ),
      ];
    }
    return BundledBook._(
      j['work'] as String? ?? '',
      j['author'] as String? ?? '',
      j['source'] as String? ?? '',
      chapters,
    );
  }

  /// The chapter's verses; each section's title heads its first verse.
  List<BibleVerse> chapter(int chapter) => [
    for (final s in _chapters[chapter] ?? const <_Section>[])
      for (var i = 0; i < s.verses.length; i++)
        i == 0 && s.title.isNotEmpty
            ? BibleVerse(
                s.verses[i].book,
                chapter,
                s.verses[i].verse,
                s.title,
                s.verses[i].text,
              )
            : s.verses[i],
  ];

  BibleVerse? verse(int chapter, int verse) {
    for (final v in this.chapter(chapter)) {
      if (v.verse == verse) return v;
    }
    return null;
  }

  /// The commentary on [verse]: its section's title, then the notes that
  /// cover it (one note may explain several verses together; [from] is the
  /// first of them). Null if there is none.
  ({int from, List<TaklaParagraph> paragraphs})? commentary(
    int chapter,
    int verse,
  ) {
    for (final s in _chapters[chapter] ?? const <_Section>[]) {
      final notes = s.notes.where((n) => n.$1.contains(verse)).toList();
      if (notes.isEmpty) continue;
      final from = notes.expand((n) => n.$1).reduce((a, b) => a < b ? a : b);
      return (
        from: from,
        paragraphs: [
          if (s.title.isNotEmpty)
            TaklaParagraph(s.title, TaklaParagraphKind.heading),
          for (final n in notes)
            for (final line in n.$2.split('\n'))
              if (line.trim().isNotEmpty)
                TaklaParagraph(line.trim(), TaklaParagraphKind.body),
        ],
      );
    }
    return null;
  }
}

class _Section {
  const _Section(this.title, this.verses, this.notes);
  final String title;
  final List<BibleVerse> verses;
  final List<(List<int>, String)> notes; // (verses, text)
}
