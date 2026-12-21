import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/book.dart';
import 'api_service.dart';

/// Downloaded EPUB files and reading positions.
///
/// Files live in `{app documents}/books/{id}_{sha}.epub`, so a new version of
/// a book (different sha256) is downloaded again and the old copy removed.
/// The last position is also kept on the phone so reading works offline;
/// the server copy (PUT /books/{id}/progress) is what syncs across devices.
class BookStore {
  BookStore._();

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'books'));
  }

  static String _name(Book b) =>
      '${b.id}_${b.sha256.isEmpty ? 'nosha' : b.sha256.substring(0, b.sha256.length.clamp(0, 16))}.epub';

  static Future<File> fileFor(Book b) async =>
      File(p.join((await _dir()).path, _name(b)));

  static Future<bool> isDownloaded(Book b) async =>
      (await fileFor(b)).existsSync();

  /// The local .epub, downloading it first if needed.
  static Future<File> ensure(
    Book b, {
    void Function(double? progress)? onProgress,
  }) async {
    final file = await fileFor(b);
    if (file.existsSync()) return file;
    await ApiService().downloadBook(b, file, onProgress: onProgress);
    // Remove older versions of the same book (and their page pictures,
    // see EpubPages).
    final mine = p.withoutExtension(file.path);
    for (final f in file.parent.listSync()) {
      final n = p.basename(f.path);
      if (n.startsWith('${b.id}_') && !f.path.startsWith(mine)) {
        try {
          f.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
    return file;
  }

  // ─── Reading position (local copy) ───────────────

  // Only where I stopped (a CFI): no percentage is computed for books.
  static String _kCfi(int id) => 'book_${id}_cfi';

  static Future<BookProgress?> localProgress(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final cfi = prefs.getString(_kCfi(id));
    if (cfi == null) return null;
    return BookProgress(cfi, 0);
  }

  static Future<void> saveLocalPosition(int id, String cfi) async =>
      (await SharedPreferences.getInstance()).setString(_kCfi(id), cfi);
}
