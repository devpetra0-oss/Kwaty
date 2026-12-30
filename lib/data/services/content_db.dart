import 'package:flutter/foundation.dart';

import 'asset_db.dart';
import 'daily_updater.dart';

/// Church texts moved from the old Android app (assets/db/content.db):
/// الأجبية and السنكسار (with the دفنار where the old app had it).
final _content = AssetDb('content', 3);

// ─── Agpya ──────────────────────────────────────────

class AgpyaHour {
  final int id;
  final String name;
  final String? intro;
  final int parts;
  const AgpyaHour(this.id, this.name, this.intro, this.parts);
}

class AgpyaPart {
  final String title;
  final String text;
  const AgpyaPart(this.title, this.text);
}

class AgpyaDb {
  AgpyaDb._();

  /// The seven hours + الستار + صلوات أخرى (id 9), in order.
  static Future<List<AgpyaHour>> hours() async {
    final db = await _content.db;
    final rows = await db.rawQuery('''
      SELECT h.id, h.name, h.intro, COUNT(i.ord) AS parts
      FROM agpya_hour h LEFT JOIN agpya_item i ON i.hour = h.id
      GROUP BY h.id ORDER BY h.id''');
    return [
      for (final r in rows)
        AgpyaHour(
          r['id'] as int,
          r['name'] as String,
          r['intro'] as String?,
          r['parts'] as int,
        ),
    ];
  }

  static Future<List<AgpyaPart>> parts(int hour) async {
    final db = await _content.db;
    final rows = await db.rawQuery(
      '''
      SELECT t.title, t.text FROM agpya_item i
      JOIN agpya_text t ON t.id = i.text_id
      WHERE i.hour = ? ORDER BY i.ord''',
      [hour],
    );
    return [
      for (final r in rows)
        AgpyaPart(r['title'] as String, r['text'] as String),
    ];
  }
}

// ─── Senksar ────────────────────────────────────────

class SenksarEntry {
  final String title;
  final String body;
  const SenksarEntry(this.title, this.body);
}

class SenksarDay {
  final int month; // Coptic month 1–13
  final int day;
  final List<SenksarEntry> entries;
  final String? difnarTitle;
  final String? difnarAdam; // الدفنار — اللحن الآدام
  final String? difnarWatos; // الدفنار — اللحن الواطس
  const SenksarDay(
    this.month,
    this.day,
    this.entries,
    this.difnarTitle,
    this.difnarAdam,
    this.difnarWatos,
  );

  bool get hasDifnar => difnarAdam != null || difnarWatos != null;
}

class SenksarDb {
  SenksarDb._();

  static Future<SenksarDay> day(int month, int day) async {
    final db = await _content.db;
    final entries = await db.query(
      'senksar_entry',
      columns: ['title', 'body'],
      where: 'month = ? AND day = ?',
      whereArgs: [month, day],
      orderBy: 'ord',
    );
    final d = await db.query(
      'senksar_day',
      where: 'month = ? AND day = ?',
      whereArgs: [month, day],
    );
    final r = d.isEmpty ? const <String, Object?>{} : d.first;
    return SenksarDay(
      month,
      day,
      [
        for (final e in entries)
          SenksarEntry(e['title'] as String, e['body'] as String),
      ],
      r['difnar_title'] as String?,
      r['difnar_adam'] as String?,
      r['difnar_watos'] as String?,
    );
  }
}

// ─── Liturgical texts (Holy Week, Kiahk) ────────────

/// One paragraph: Arabic and/or Coptic (Athanasius encoding).
class LiturgyLine {
  final String? ar;
  final String? co;
  const LiturgyLine(this.ar, this.co);
}

/// A titled block of paragraphs inside a service.
class LiturgySection {
  final String title;
  final String? subtitle;
  final List<LiturgyLine> lines;
  const LiturgySection(this.title, this.subtitle, this.lines);
}

/// A list entry (day / hour / Kiahk title).
class LiturgyItem {
  final int id;
  final String name;
  final String? subtitle;
  const LiturgyItem(this.id, this.name, [this.subtitle]);
}

/// Groups consecutive rows with the same (title, subtitle) into sections.
List<LiturgySection> _sections(
  List<Map<String, Object?>> rows, {
  required String titleKey,
  String? subtitleKey,
  String? fallbackTitle,
}) {
  final out = <LiturgySection>[];
  String? lastKey;
  for (final r in rows) {
    final title = (r[titleKey] as String?) ?? fallbackTitle ?? '';
    final sub = subtitleKey == null ? null : r[subtitleKey] as String?;
    final key = '$title\u0000${sub ?? ''}';
    if (key != lastKey) {
      out.add(LiturgySection(title, sub, []));
      lastKey = key;
    }
    out.last.lines.add(LiturgyLine(r['ar'] as String?, r['co'] as String?));
  }
  return out;
}

/// البصخة المقدسة — days/nights → hours → texts.
class HolyWeekDb {
  HolyWeekDb._();

  /// The 11 days and nights, each with its hours (services), in order.
  static Future<List<(LiturgyItem, List<LiturgyItem>)>> days() async {
    final db = await _content.db;
    final days = await db.query('holyweek_day', orderBy: 'ord');
    final hours = await db.query('holyweek_hour', orderBy: 'day, ord');
    return [
      for (final d in days)
        (
          LiturgyItem(
            d['id'] as int,
            d['name'] as String,
            d['subtitle'] as String?,
          ),
          [
            for (final h in hours.where((h) => h['day'] == d['id']))
              LiturgyItem(
                h['id'] as int,
                h['name'] as String,
                h['subtitle'] as String?,
              ),
          ],
        ),
    ];
  }

  static Future<List<LiturgySection>> hour(int id) async {
    final db = await _content.db;
    final rows = await db.query(
      'holyweek_text',
      where: 'hour = ?',
      whereArgs: [id],
      orderBy: 'ord',
    );
    return _sections(rows, titleKey: 'title', subtitleKey: 'subtitle');
  }
}

/// الأبصلمودية الكيهكية — parts (عشية / نصف الليل) → titles → texts.
class KiahkDb {
  KiahkDb._();

  static Future<List<(LiturgyItem, List<LiturgyItem>)>> parts() async {
    final db = await _content.db;
    final days = await db.query('kiahk_day', orderBy: 'ord');
    final titles = await db.query('kiahk_title', orderBy: 'day, ord');
    return [
      for (final d in days)
        (
          LiturgyItem(d['id'] as int, d['name'] as String),
          [
            for (final t in titles.where((t) => t['day'] == d['id']))
              LiturgyItem(t['id'] as int, t['title'] as String),
          ],
        ),
    ];
  }

  static Future<List<LiturgySection>> title(int id, String name) async {
    final db = await _content.db;
    final rows = await db.query(
      'kiahk_text',
      where: 'title = ?',
      whereArgs: [id],
      orderBy: 'ord',
    );
    return _sections(rows, titleKey: 'subtitle', fallbackTitle: name);
  }
}

// ─── Daily content («رحلتك النهاردة») ───────────────

/// One day of the old app's Daily.xml (by day of the year, any year).
class DailyContent {
  final DateTime date; // the date this content is for
  final String? verse, verseRef; // آية اليوم
  final String? ndVerse, ndRef, meditation; // يوم جديد
  final String? exercise; // تدريب يومي
  final String? father, fatherBy; // أقوال الآباء
  final String? question, answer; // حاجة تحيّر
  final String? prayer; // صلاة ارتجالية
  final String? infoTitle, info; // معلومة جديدة
  final String? thought; // حياتي أحلى

  const DailyContent({
    required this.date,
    this.verse,
    this.verseRef,
    this.ndVerse,
    this.ndRef,
    this.meditation,
    this.exercise,
    this.father,
    this.fatherBy,
    this.question,
    this.answer,
    this.prayer,
    this.infoTitle,
    this.info,
    this.thought,
  });

  factory DailyContent.fromRow(DateTime date, Map<String, Object?> r) =>
      DailyContent(
        date: date,
        verse: r['verse'] as String?,
        verseRef: r['verse_ref'] as String?,
        ndVerse: r['nd_verse'] as String?,
        ndRef: r['nd_ref'] as String?,
        meditation: r['meditation'] as String?,
        exercise: r['exercise'] as String?,
        father: r['father'] as String?,
        fatherBy: r['father_by'] as String?,
        question: r['question'] as String?,
        answer: r['answer'] as String?,
        prayer: r['prayer'] as String?,
        infoTitle: r['info_title'] as String?,
        info: r['info'] as String?,
        thought: r['thought'] as String?,
      );

  /// Text split into paragraphs.
  static List<String> paragraphs(String? s) => [
    for (final p in (s ?? '').split('\n'))
      if (p.trim().isNotEmpty) p.trim(),
  ];
}

class DailyDb {
  DailyDb._();

  /// Bumped when newer content is downloaded (see [DailyUpdater]).
  static ValueListenable<int> get changes => DailyStore.changes;

  static Future<DailyContent?> _day(DateTime d) async {
    // Content downloaded from the server wins over the bundled v59.
    try {
      if (await DailyStore.hasContent()) {
        final r = await DailyStore.day(d.month, d.day);
        if (r != null) return DailyContent.fromRow(d, r);
      }
    } catch (_) {}
    final db = await _content.db;
    final rows = await db.query(
      'daily',
      where: 'month = ? AND day = ?',
      whereArgs: [d.month, d.day],
    );
    return rows.isEmpty ? null : DailyContent.fromRow(d, rows.first);
  }

  /// Every verse of «آية اليوم» and «يوم جديد», as (text, ref), for the
  /// «آية تيك آواي» game. Downloaded content wins over the bundled one.
  static Future<List<(String, String)>> verses() async {
    List<Map<String, Object?>> rows = const [];
    try {
      if (await DailyStore.hasContent()) rows = await DailyStore.all();
    } catch (_) {}
    if (rows.isEmpty) {
      final db = await _content.db;
      rows = await db.query(
        'daily',
        columns: ['verse', 'verse_ref', 'nd_verse', 'nd_ref'],
      );
    }
    return [
      for (final r in rows)
        for (final (v, ref) in [
          (r['verse'], r['verse_ref']),
          (r['nd_verse'], r['nd_ref']),
        ])
          if (v is String && v.trim().isNotEmpty && ref is String) (v, ref),
    ];
  }

  /// Content for [date]. When that day has nothing for this screen
  /// ([has] is false — e.g. 29 Feb or a day without a question), falls back
  /// to the closest earlier day that has it, like the old app (≤ 7 days).
  static Future<DailyContent?> forDate(
    DateTime date, {
    bool Function(DailyContent c)? has,
  }) async {
    for (var back = 0; back <= 7; back++) {
      final d = DateTime(date.year, date.month, date.day - back);
      final c = await _day(d);
      if (c != null && (has == null || has(c))) return c;
    }
    return null;
  }
}
