import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Where I stopped in a book.
class ReadingPosition {
  final int book;
  final int chapter;
  final int verse;
  final DateTime updatedAt;
  const ReadingPosition(this.book, this.chapter, this.verse, this.updatedAt);
}

/// A saved verse (آياتي المحفوظة).
class VerseBookmark {
  final int book;
  final int chapter;
  final int verse;
  final String text;
  final String? note;
  final DateTime createdAt;
  const VerseBookmark(
    this.book,
    this.chapter,
    this.verse,
    this.text,
    this.note,
    this.createdAt,
  );

  bool get newTestament => book >= 49;
}

/// The user's own Bible data, kept on the phone in `user_data.db`
/// (writable, separate from the read-only bible.db):
/// saved verses, highlights, finished chapters and reading positions.
class ReadingDb {
  ReadingDb._();

  /// Bumped after every write so screens showing this data can refresh.
  static final changes = ValueNotifier<int>(0);

  /// Tests: sqflite_common_ffi + in-memory path.
  static DatabaseFactory? factoryOverride;
  static String? pathOverride;

  static Future<Database>? _db;
  static Future<Database> get _open => _db ??= _openDb().catchError((Object e) {
    _db = null;
    throw e;
  });

  static Future<Database> _openDb() async {
    final factory = factoryOverride ?? databaseFactory;
    final path =
        pathOverride ??
        p.join(await factory.getDatabasesPath(), 'user_data.db');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          final b = db.batch();
          b.execute('''
            CREATE TABLE bookmark (
              book INTEGER NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
              text TEXT NOT NULL, note TEXT, created_at INTEGER NOT NULL,
              PRIMARY KEY (book, chapter, verse))''');
          b.execute('''
            CREATE TABLE highlight (
              book INTEGER NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
              color TEXT NOT NULL DEFAULT 'gold', created_at INTEGER NOT NULL,
              PRIMARY KEY (book, chapter, verse))''');
          b.execute('''
            CREATE TABLE chapter_read (
              book INTEGER NOT NULL, chapter INTEGER NOT NULL, read_at INTEGER NOT NULL,
              PRIMARY KEY (book, chapter))''');
          b.execute('''
            CREATE TABLE reading_position (
              book INTEGER PRIMARY KEY, chapter INTEGER NOT NULL,
              verse INTEGER NOT NULL, updated_at INTEGER NOT NULL)''');
          await b.commit(noResult: true);
        },
      ),
    );
  }

  static int get _now => DateTime.now().millisecondsSinceEpoch;
  static DateTime _time(Object? ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms as int);

  static void _changed() => changes.value++;

  // ─── Reading position ─────────────────────────────

  static Future<void> setPosition(int book, int chapter, int verse) async {
    final db = await _open;
    await db.insert('reading_position', {
      'book': book,
      'chapter': chapter,
      'verse': verse,
      'updated_at': _now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _changed();
  }

  static ReadingPosition _pos(Map<String, Object?> r) => ReadingPosition(
    r['book'] as int,
    r['chapter'] as int,
    r['verse'] as int,
    _time(r['updated_at']),
  );

  /// Last place read in any book.
  static Future<ReadingPosition?> lastPosition() async {
    final db = await _open;
    final r = await db.query(
      'reading_position',
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    return r.isEmpty ? null : _pos(r.first);
  }

  static Future<ReadingPosition?> positionIn(int book) async {
    final db = await _open;
    final r = await db.query(
      'reading_position',
      where: 'book = ?',
      whereArgs: [book],
    );
    return r.isEmpty ? null : _pos(r.first);
  }

  // ─── Finished chapters ────────────────────────────

  static Future<Set<int>> readChapters(int book) async {
    final db = await _open;
    final r = await db.query(
      'chapter_read',
      columns: ['chapter'],
      where: 'book = ?',
      whereArgs: [book],
    );
    return {for (final x in r) x['chapter'] as int};
  }

  static Future<void> setChapterRead(int book, int chapter, bool read) async {
    final db = await _open;
    if (read) {
      await db.insert('chapter_read', {
        'book': book,
        'chapter': chapter,
        'read_at': _now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete(
        'chapter_read',
        where: 'book = ? AND chapter = ?',
        whereArgs: [book, chapter],
      );
    }
    _changed();
  }

  /// Chapters marked read at or after [since], as `book * 1000 + chapter`
  /// («جدول قرايتي» counts only what was read after it started).
  static Future<Set<int>> readSince(DateTime since) async {
    final db = await _open;
    final r = await db.query(
      'chapter_read',
      columns: ['book', 'chapter'],
      where: 'read_at >= ?',
      whereArgs: [since.millisecondsSinceEpoch],
    );
    return {
      for (final x in r) (x['book'] as int) * 1000 + (x['chapter'] as int),
    };
  }

  /// book id → number of finished chapters.
  static Future<Map<int, int>> readCounts() async {
    final db = await _open;
    final r = await db.rawQuery(
      'SELECT book, COUNT(*) AS n FROM chapter_read GROUP BY book',
    );
    return {for (final x in r) x['book'] as int: x['n'] as int};
  }

  // ─── Saved verses ─────────────────────────────────

  static Future<Set<int>> bookmarkedVerses(int book, int chapter) async {
    final db = await _open;
    final r = await db.query(
      'bookmark',
      columns: ['verse'],
      where: 'book = ? AND chapter = ?',
      whereArgs: [book, chapter],
    );
    return {for (final x in r) x['verse'] as int};
  }

  static Future<bool> isBookmarked(int book, int chapter, int verse) async {
    final db = await _open;
    final r = await db.query(
      'bookmark',
      columns: ['verse'],
      where: 'book = ? AND chapter = ? AND verse = ?',
      whereArgs: [book, chapter, verse],
    );
    return r.isNotEmpty;
  }

  static Future<void> addBookmark(
    int book,
    int chapter,
    int verse,
    String text,
  ) async {
    final db = await _open;
    await db.insert('bookmark', {
      'book': book,
      'chapter': chapter,
      'verse': verse,
      'text': text,
      'created_at': _now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    _changed();
  }

  static Future<void> removeBookmark(int book, int chapter, int verse) async {
    final db = await _open;
    await db.delete(
      'bookmark',
      where: 'book = ? AND chapter = ? AND verse = ?',
      whereArgs: [book, chapter, verse],
    );
    _changed();
  }

  /// Returns the new state (true = saved).
  static Future<bool> toggleBookmark(
    int book,
    int chapter,
    int verse,
    String text,
  ) async {
    if (await isBookmarked(book, chapter, verse)) {
      await removeBookmark(book, chapter, verse);
      return false;
    }
    await addBookmark(book, chapter, verse, text);
    return true;
  }

  static Future<void> setBookmarkNote(
    int book,
    int chapter,
    int verse,
    String? note,
  ) async {
    final db = await _open;
    await db.update(
      'bookmark',
      {'note': (note == null || note.trim().isEmpty) ? null : note.trim()},
      where: 'book = ? AND chapter = ? AND verse = ?',
      whereArgs: [book, chapter, verse],
    );
    _changed();
  }

  /// Newest first.
  static Future<List<VerseBookmark>> bookmarks() async {
    final db = await _open;
    final r = await db.query('bookmark', orderBy: 'created_at DESC');
    return [
      for (final x in r)
        VerseBookmark(
          x['book'] as int,
          x['chapter'] as int,
          x['verse'] as int,
          x['text'] as String,
          x['note'] as String?,
          _time(x['created_at']),
        ),
    ];
  }

  // ─── Highlights ───────────────────────────────────

  static Future<Set<int>> highlightedVerses(int book, int chapter) async {
    final db = await _open;
    final r = await db.query(
      'highlight',
      columns: ['verse'],
      where: 'book = ? AND chapter = ?',
      whereArgs: [book, chapter],
    );
    return {for (final x in r) x['verse'] as int};
  }

  static Future<void> setHighlight(
    int book,
    int chapter,
    int verse,
    bool on,
  ) async {
    final db = await _open;
    if (on) {
      await db.insert('highlight', {
        'book': book,
        'chapter': chapter,
        'verse': verse,
        'created_at': _now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete(
        'highlight',
        where: 'book = ? AND chapter = ? AND verse = ?',
        whereArgs: [book, chapter, verse],
      );
    }
    _changed();
  }
}
