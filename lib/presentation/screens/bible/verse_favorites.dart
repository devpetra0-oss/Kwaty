import '../../../data/services/bible_db.dart';
import '../../../data/services/reading_db.dart';
import 'bible_books_screen.dart';

/// "١ بطرس ٥ : ١٠" / "يوحنا 3:16" → (book id, chapter, verse).
(int, int, int)? parseVerseRef(String ref) {
  const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var t = ref;
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  final m = RegExp(r'^(.*?)\s*(\d+)\s*[:：.،,]\s*(\d+)').firstMatch(t.trim());
  if (m == null) return null;
  final book = findBibleBook(m.group(1)!);
  if (book == null) return null;
  return (book.id, int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// "1بط 1 : 16" → "بطرس الأولى ١ : ١٦" (unknown books: digits only).
String prettyVerseRef(String ref) {
  final r = parseVerseRef(ref);
  if (r != null) {
    final name = bibleBookById(r.$1)?.shortName;
    // Keep extra verses ("46، 47", "5؛ 5: 8") as written.
    final m = RegExp(r'[:：]\s*[0-9٠-٩]+(.*)$').firstMatch(ref);
    final rest = (m?.group(1) ?? '').trim();
    if (name != null) {
      return '$name ${arDigits(r.$2)} : ${arDigits(r.$3)}${rest.isEmpty ? '' : ' ${_ar(rest)}'}';
    }
  }
  return _ar(ref);
}

String _ar(String s) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return s.replaceAllMapped(RegExp('[0-9]'), (m) => d[int.parse(m[0]!)]);
}

/// Saving a verse shown by its reference (آية اليوم, يوم جديد…) into
/// «آياتي المحفوظة» — the same store as the chapter screen's «حفظ».
class VerseFavorites {
  VerseFavorites._();

  static Future<bool> isSaved(String ref) async {
    final r = parseVerseRef(ref);
    if (r == null) return false;
    return ReadingDb.isBookmarked(r.$1, r.$2, r.$3);
  }

  /// Returns the new state, or null when the reference can't be read.
  /// Saves the Bible text from the app's Bible when it has it.
  static Future<bool?> toggle(String ref, String shownText) async {
    final r = parseVerseRef(ref);
    if (r == null) return null;
    var text = shownText;
    try {
      final v = await BibleDb.verse(r.$1, r.$2, r.$3);
      if (v != null) text = v.text;
    } catch (_) {}
    return ReadingDb.toggleBookmark(r.$1, r.$2, r.$3, text);
  }
}
