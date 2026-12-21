import 'package:flutter/material.dart';
import '../../../data/models/book.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/book_store.dart';
import '../../design/q_kit.dart';
import 'book_reader_screen.dart';
import 'library_widgets.dart';

/// Book page: cover, details and "اقرأ / كمّل القراية". The .epub is
/// downloaded once (with the Bearer token) and opened in the reader.
class BookScreen extends StatefulWidget {
  final Book book;
  const BookScreen({super.key, required this.book});

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late Book _book = widget.book;
  bool _downloaded = false;
  bool _busy = false;
  double? _dl; // download progress, null = unknown
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// My position on this phone right away, then the latest details from
  /// the server (which may be slow). The phone's position always wins: it's
  /// saved on every page turn, the server's copy a few seconds later.
  Future<void> _refresh() async {
    BookProgress? local;
    try {
      local = await BookStore.localProgress(_book.id);
      final downloaded = await BookStore.isDownloaded(_book);
      if (!mounted) return;
      setState(() {
        _downloaded = downloaded;
        if (local != null) _book = _book.withProgress(local);
      });
    } catch (_) {}
    try {
      final b = await ApiService().book(widget.book.id);
      if (mounted) {
        setState(() => _book = local != null ? b.withProgress(local) : b);
      }
    } catch (_) {}
  }

  Future<void> _read() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _dl = 0;
    });
    try {
      final file = await BookStore.ensure(
        _book,
        onProgress: (p) {
          if (mounted) setState(() => _dl = p);
        },
      );
      if (!mounted) return;
      setState(() => _downloaded = true);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BookReaderScreen(book: _book, file: file),
        ),
      );
      await _refresh();
    } on ApiException catch (e) {
      if (mounted) qToast(context, e.message);
    } catch (_) {
      if (mounted) qToast(context, 'مقدرناش نفتح الكتاب، جرّب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return mb >= 1
        ? '${arNum(mb.round())} م.ب'
        : '${arNum((bytes / 1024).round())} ك.ب';
  }

  @override
  Widget build(BuildContext context) {
    final b = _book;
    // Started = a saved position (no percentage is computed or shown).
    final started = (b.progress?.cfi ?? '').isNotEmpty;
    String label;
    if (_busy && !_downloaded) {
      label = _dl == null
          ? 'بيتحمّل…'
          : 'بيتحمّل ${arNum(((_dl ?? 0) * 100).round())}٪';
    } else if (started) {
      label = 'كمّل القراية';
    } else {
      label = 'اقرأ الكتاب';
    }
    final bottom = MediaQuery.of(context).padding.bottom;
    return QPage(
      child: Column(
        children: [
          QHeader(title: b.title, subtitle: b.collectionName ?? 'المكتبة'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Center(
                  child: SizedBox(
                    width: 170,
                    child: BookCoverView(book: b, height: 250, radius: 18),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  b.title,
                  textAlign: TextAlign.center,
                  style: QT.kufi(20, w: FontWeight.w800),
                ),
                if (b.author != null && b.author!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    b.author!,
                    textAlign: TextAlign.center,
                    style: QT.plex(14, w: FontWeight.w600, c: QC.brown),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (b.category != null)
                      QPill(b.category!.name, fontSize: 12),
                    if (_size(b.fileSize).isNotEmpty)
                      QPill(
                        'EPUB · ${_size(b.fileSize)}',
                        bg: QC.surface,
                        fg: QC.muted,
                        fontSize: 12,
                      ),
                    if (_downloaded)
                      QPill(
                        'متحمّل على الموبايل',
                        bg: QC.greenSoft,
                        fg: QC.green,
                        fontSize: 12,
                      ),
                  ],
                ),
                if (b.description != null && b.description!.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const QSectionTitle('عن الكتاب', size: 16),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      b.description!,
                      maxLines: _expanded ? null : 5,
                      overflow: _expanded ? null : TextOverflow.ellipsis,
                      style: QT.plex(14, c: QC.cocoa, h: 1.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottom),
            decoration: BoxDecoration(
              color: QC.surface,
              border: Border(top: BorderSide(color: QC.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_busy && !_downloaded && _dl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: _dl,
                      minHeight: 4,
                      backgroundColor: QC.border,
                      color: QC.green,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                QButton(
                  label: label,
                  bg: QC.green,
                  loading: _busy && _downloaded,
                  onTap: _busy ? null : _read,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
