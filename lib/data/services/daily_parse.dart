// Dart port of tool/db/daily_parse.mjs — parses the old app's Daily.xml
// (one <Date> per day of the year, no year) into rows for the `daily` table.
// Keep the two in sync: test/daily_parse_test.dart checks this parser
// against the rows the Node script put in assets/db/content.db.

const _ent = {
  '&gt;': '>',
  '&lt;': '<',
  '&amp;': '&',
  '&quot;': '"',
  '&apos;': "'",
  '&nbsp;': ' ',
};
String _decode(String s) => s.replaceAllMapped(
  RegExp(r'&(gt|lt|amp|quot|apos|nbsp);'),
  (m) => _ent[m[0]]!,
);

/// Trim each line, drop empty ones; paragraphs separated by "\n".
String dailyClean(String? s) => _decode(s ?? '')
    .replaceAll('\r', '')
    .split('\n')
    .map(
      (l) => l
          .replaceAll(RegExp('[ \t ]+'), ' ')
          .replaceAllMapped(RegExp(r'\s+([.،,!؟?])'), (m) => m[1]!)
          .trim(),
    )
    .where((l) => l.isNotEmpty)
    .join('\n');

/// Re-joins lines the source wrapped mid-sentence; a new paragraph only
/// starts after a line that ends a sentence.
String _reflow(String s) {
  final out = <String>[];
  final ends = RegExp(r'[.!؟?:»"”)]$');
  for (final line in s.split('\n')) {
    if (out.isNotEmpty && !ends.hasMatch(out.last)) {
      out[out.length - 1] = '${out.last} $line';
    } else {
      out.add(line);
    }
  }
  return out.join('\n');
}

String _field(String d, String t) {
  final m = RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(d);
  return m == null ? '' : _reflow(dailyClean(m[1]));
}

final _tashkeel = RegExp('[ً-ْٰـ]');
const _num = '[0-9٠-٩]+';
// Book: optional 1/2/3 + one word, or a two-word name ending in الأول/الثاني….
const _book =
    '(?:[123١٢٣]\\s*)?[ء-يً-ْ]+(?:\\s+(?:الأول|الاول|الثاني|الأولى|الاولى|الثانية|الثالثة))?';
// "... اف 5 : 10" / "(عب 1: 6)" / "مت : 24 : 46، 47" / "لو 13" at the very end.
final _refEnd = RegExp(
  '[("“\\s]*($_book)\\s*[:：]?\\s*($_num)(?:\\s*[:：]\\s*($_num(?:[\\s\\-–،,؛:：]+$_num)*))?\\s*[)"”.\\s]*\$',
);

/// Splits "text … اف 5 : 10" / "text "(عب 1: 6)"" → (text, ref).
(String, String) splitDailyVerse(String raw) {
  var s = dailyClean(raw).replaceAll('\n', ' ').trim();
  if (s.isEmpty) return ('', '');
  // Sources sometimes open the quote before the text: "(text "(ref
  s = s.replaceFirst(RegExp(r'^["“(]+'), '');
  final m = _refEnd.firstMatch(s);
  if (m == null) return (s.replaceAll(RegExp('["“”]'), '').trim(), '');
  final ref =
      '${m[1]} ${m[2]}${m[3] != null ? ' : ${m[3]!.replaceAll(RegExp(r'\s+'), ' ').trim()}' : ''}';
  final text = s
      .substring(0, m.start)
      .replaceAll(RegExp('["“”]'), '')
      .replaceFirst(RegExp(r'[\s(]+$'), '')
      .trim();
  return (text, ref.replaceAll(RegExp(r'\s+'), ' '));
}

// Titles that start a father's name at the end of a saying (no tashkeel).
final _author = RegExp(
  r'[\s.،"“”(]((?:ل?القديس(?:ة)?|البابا|الأب|الاب|أبونا|ابونا|الأنبا|الانبا|الشيخ|القمص|القس|مار|الراهب|العلامة|المتنيح|قداسة|نيافة|الطوباوي|الشهيد|المطران|الأسقف|الاسقف|أنبا|انبا|ماراسحق|مار اسحق)\s[^.!؟?"«»“”]{2,60}|العظيم أنطونيوس)$',
);

/// "saying … القديس أغسطينوس" → (saying, author).
(String, String) splitDailyFather(String raw) {
  final s = dailyClean(raw).replaceAll(',,,,', '\n').replaceAll(_tashkeel, '');
  final lines = s.split('\n');
  final last = lines.last.replaceFirst(RegExp(r'[\s.)]+$'), '');
  final m = _author.firstMatch(last);
  if (m != null && m.start > 10) {
    lines[lines.length - 1] = last
        .substring(0, m.start + 1)
        .replaceFirst(RegExp(r'[\s،"“”(]+$'), '')
        .trim();
    return (
      lines.where((l) => l.isNotEmpty).join('\n'),
      m[1]!.replaceFirst(RegExp('^ل(?=القديس)'), '').trim(),
    );
  }
  // A last line that is just a name.
  if (lines.length > 1 &&
      last.split(' ').length <= 6 &&
      !RegExp(r'[.!؟?]$').hasMatch(last)) {
    return (lines.sublist(0, lines.length - 1).join('\n'), last);
  }
  return (s, '');
}

/// Rows keyed like the `daily` table's columns; empty fields are null.
List<Map<String, Object?>> parseDailyXml(String xml) {
  final rows = <Map<String, Object?>>[];
  String? n(String s) => s.isEmpty ? null : s;
  for (final m in RegExp(r'<Date>(.*?)</Date>', dotAll: true).allMatches(xml)) {
    final d = m[1]!;
    final month = int.tryParse(_field(d, 'Month')) ?? 0;
    final day = int.tryParse(_field(d, 'Day')) ?? 0;
    if (month == 0 || day == 0) continue;
    final (verse, verseRef) = splitDailyVerse(_field(d, 'Verse'));
    final (ndVerse, ndRef) = splitDailyVerse(_field(d, 'DailyVerse'));
    final (father, fatherBy) = splitDailyFather(_field(d, 'Father'));
    final infoTitle = _field(
      d,
      'GeneralInfoTitle',
    ).replaceFirst(RegExp(r'[:：\s]+$'), '');
    rows.add({
      'month': month,
      'day': day,
      'verse': n(verse),
      'verse_ref': n(verseRef),
      'nd_verse': n(ndVerse),
      'nd_ref': n(ndRef),
      'meditation': n(_field(d, 'Meditation')),
      'exercise': n(_field(d, 'Exercise')),
      'father': n(father),
      'father_by': n(fatherBy),
      'question': n(_field(d, 'Ques')),
      'answer': n(_field(d, 'Answer')),
      'prayer': n(_field(d, 'Pray')),
      'info_title': n(infoTitle),
      'info': n(_field(d, 'GeneralInfo')),
      'thought': n(_field(d, 'Info')),
    });
  }
  return rows;
}
