import 'asset_db.dart';
import 'bible_db.dart';

/// الترانيم moved from the old Android app (assets/db/hymns.db, built by
/// tool/db/build_hymns.mjs). Ids are the old app's numbers, so they are
/// stable across versions and safe to put in a meeting's QR code.
final _hymns = AssetDb('hymns', 1);

class Hymn {
  final int id;
  final String title;
  final String letter;
  const Hymn(this.id, this.title, this.letter);

  factory Hymn.fromRow(Map<String, Object?> r) =>
      Hymn(r['id'] as int, r['title'] as String, r['letter'] as String? ?? '');

  @override
  bool operator ==(Object other) => other is Hymn && other.id == id;
  @override
  int get hashCode => id;
}

/// One block of lyrics: the chorus (القرار) or a stanza.
class HymnSection {
  final bool chorus;
  final List<String> lines;
  const HymnSection(this.chorus, this.lines);
}

/// "(اترك كل شيء)2" → "(اترك كل شيء) ×٢" — the source marks repeats with a
/// number right after the closing bracket.
String hymnLine(String s) => s.replaceAllMapped(
  RegExp(r'\)\s*([0-9]+)'),
  (m) => ') ×${_arDigits(m[1]!)}',
);

String _arDigits(String s) =>
    s.replaceAllMapped(RegExp('[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class HymnDb {
  HymnDb._();

  /// Letters that have hymns, in alphabet order (for the letter strip).
  static Future<List<String>> letters() async {
    final db = await _hymns.db;
    final rows = await db.rawQuery('SELECT DISTINCT letter FROM hymn');
    final have = {for (final r in rows) r['letter'] as String};
    return [
      for (final l in alphabet)
        if (have.contains(l)) l,
    ];
  }

  static const alphabet = [
    'أ', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', //
    'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
  ];

  static Future<List<Hymn>> all() async {
    final db = await _hymns.db;
    final rows = await db.query(
      'hymn',
      columns: ['id', 'title', 'letter'],
      orderBy: 'id',
    );
    return rows.map(Hymn.fromRow).toList();
  }

  static Future<List<Hymn>> byLetter(String letter) async {
    final db = await _hymns.db;
    final rows = await db.query(
      'hymn',
      columns: ['id', 'title', 'letter'],
      where: 'letter = ?',
      whereArgs: [letter],
      orderBy: 'id',
    );
    return rows.map(Hymn.fromRow).toList();
  }

  static Future<Hymn?> get(int id) async {
    final r = await byIds([id]);
    return r.isEmpty ? null : r.first;
  }

  /// In the given order; unknown ids are skipped.
  static Future<List<Hymn>> byIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final db = await _hymns.db;
    final rows = await db.query(
      'hymn',
      columns: ['id', 'title', 'letter'],
      where: 'id IN (${List.filled(ids.toSet().length, '?').join(',')})',
      whereArgs: ids.toSet().toList(),
    );
    final byId = {for (final r in rows) r['id'] as int: Hymn.fromRow(r)};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// Title matches first, then hymns that have the words in their lyrics.
  static Future<List<Hymn>> search(String query, {int limit = 200}) async {
    final words = BibleDb.normalize(
      query,
    ).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    String like(String w) =>
        '%${w.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%';
    final db = await _hymns.db;
    Future<List<Hymn>> where(String col) async => (await db.query(
      'hymn',
      columns: ['id', 'title', 'letter'],
      where: words.map((_) => "$col LIKE ? ESCAPE '\\'").join(' AND '),
      whereArgs: [for (final w in words) like(w)],
      orderBy: 'id',
      limit: limit,
    )).map(Hymn.fromRow).toList();
    final byTitle = await where('plain');
    final seen = byTitle.map((h) => h.id).toSet();
    final byText = (await where(
      'body_plain',
    )).where((h) => !seen.contains(h.id));
    return [...byTitle, ...byText].take(limit).toList();
  }

  static Future<List<HymnSection>> sections(int id) async {
    final db = await _hymns.db;
    final rows = await db.query(
      'hymn_line',
      where: 'hymn = ?',
      whereArgs: [id],
      orderBy: 'ord',
    );
    final out = <HymnSection>[];
    int? sec;
    for (final r in rows) {
      if (r['sec'] != sec) {
        sec = r['sec'] as int;
        out.add(HymnSection(r['kind'] == 'c', []));
      }
      out.last.lines.add(r['text'] as String);
    }
    return out;
  }
}
