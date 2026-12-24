import 'package:sqflite/sqflite.dart';
import 'asset_db.dart';

/// One verse of the Van Dyck text, from the old app's database.
class BibleVerse {
  final int book; // app book id (see otGroups / ntGroups)
  final int chapter;
  final int verse;
  final String? heading; // section title shown above the verse
  final String text;
  const BibleVerse(
    this.book,
    this.chapter,
    this.verse,
    this.heading,
    this.text,
  );

  factory BibleVerse.fromRow(Map<String, Object?> r) => BibleVerse(
    r['book'] as int,
    r['chapter'] as int,
    r['verse'] as int,
    r['heading'] as String?,
    r['text'] as String,
  );
}

/// Local, read-only Bible (assets/db/bible.db), built from the old Android
/// app's kwaty.db. Has all 75 books: the 66 and the deuterocanonical ones
/// (app ids 40–48).
class BibleDb {
  BibleDb._();

  /// Bump when assets/db/bible.db changes so devices get the new copy.
  /// 2: the deuterocanonical books were added.
  static final _db = AssetDb("bible", 2);
  static Future<Database> get _open => _db.db;

  /// Opens the database ahead of time (the first run also copies the 13 MB
  /// file out of the app), so the first chapter opens without waiting.
  /// Safe to call more than once; errors are ignored (opening retries).
  static Future<void> warmUp() async {
    try {
      final db = await _open;
      await db.rawQuery('SELECT text FROM verse WHERE book = 1 LIMIT 1');
    } catch (_) {}
  }

  static bool hasText(int bookId) => bookId >= 1 && bookId <= 75;

  static Future<List<BibleVerse>> chapter(int bookId, int chapter) async {
    if (!hasText(bookId)) return const [];
    final db = await _open;
    final rows = await db.query(
      'verse',
      columns: ['book', 'chapter', 'verse', 'heading', 'text'],
      where: 'book = ? AND chapter = ?',
      whereArgs: [bookId, chapter],
      orderBy: 'verse',
    );
    return rows.map(BibleVerse.fromRow).toList();
  }

  static Future<BibleVerse?> verse(int bookId, int chapter, int verse) async {
    if (!hasText(bookId)) return null;
    final db = await _open;
    final rows = await db.query(
      'verse',
      columns: ['book', 'chapter', 'verse', 'heading', 'text'],
      where: 'book = ? AND chapter = ? AND verse = ?',
      whereArgs: [bookId, chapter, verse],
    );
    return rows.isEmpty ? null : BibleVerse.fromRow(rows.first);
  }

  /// Verses containing every word of [query] (diacritics and alef/ya/ta
  /// marbuta forms ignored), in Bible order.
  static Future<List<BibleVerse>> search(
    String query, {
    int limit = 200,
  }) async {
    final words = normalize(query).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) return const [];
    final db = await _open;
    final rows = await db.query(
      'verse',
      columns: ['book', 'chapter', 'verse', 'heading', 'text'],
      where: words.map((_) => "plain LIKE ? ESCAPE '\\'").join(' AND '),
      whereArgs: [
        for (final w in words)
          '%${w.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%',
      ],
      orderBy: 'book, chapter, verse',
      limit: limit,
    );
    return rows.map(BibleVerse.fromRow).toList();
  }

  /// Same normalisation used for the `plain` column when the DB was built.
  static String normalize(String s) => s
      .replaceAll(RegExp('[ً-ْٰـ]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp('[«»"“”]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
