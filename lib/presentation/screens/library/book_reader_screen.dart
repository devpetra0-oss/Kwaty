import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import '../../../data/models/book.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/book_store.dart';
import '../../../data/services/epub_pages.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'picture_book.dart';

/// EPUB reader: pages turned by swiping left/right or the buttons below,
/// no percentage. A book of page pictures (a scanned book) is shown by
/// [PictureBook] (native, instant); a text book by epub.js in a WebView. Opens at my last position and saves it on
/// the phone right away and on the server (debounced, and on exit).
class BookReaderScreen extends StatefulWidget {
  final Book book;
  final File file;
  const BookReaderScreen({super.key, required this.book, required this.file});

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen>
    with ReadingFontListener {
  static const _fontSizes = [15.0, 17.0, 19.0, 22.0, 25.0];
  static const _toc =
      '<path d="M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"/>';

  final _controller = EpubController();
  late final EpubSource _source = EpubSource.fromFile(widget.file);
  int get _font => ReadingFont.level.value; // shared, remembered
  bool _loaded = false;
  String? _error;
  List<EpubChapter> _chapters = const [];

  /// epub.js reads every chapter of the book to compute "locations" (only
  /// used for a percentage) unless it's given some. We show no percentage,
  /// so one placeholder location makes it skip that work entirely.
  static const _noLocations = '["epubcfi(/6/2!/4/1:0)"]';

  // Last position not yet sent to the server.
  String? _pendingCfi;
  Timer? _saveTimer;

  /// Where to open: the position saved on this phone (written on every page
  /// turn, so always the latest), else the server's copy. Read here, before
  /// the book is shown, so it never opens at an older position.
  String? _startCfi;
  bool _startReady = false;

  /// The page pictures when this is a picture book, else null.
  List<File>? _pages;
  PageController? _pageCtl;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final results = await Future.wait<Object?>([
      BookStore.localProgress(
        widget.book.id,
      ).then((l) => l?.cfi).catchError((Object _) => null),
      EpubPages.of(widget.file).catchError((Object _) => null),
    ]);
    if (!mounted) return;
    final cfi = results[0] as String?;
    final pages = results[1] as List<File>?;
    setState(() {
      _startCfi = (cfi != null && cfi.isNotEmpty)
          ? cfi
          : widget.book.progress?.cfi;
      if (pages != null && pages.isNotEmpty) {
        _pages = pages;
        _pageCtl = PageController(
          initialPage: EpubPages.pageOf(_startCfi).clamp(0, pages.length - 1),
        );
        _loaded = true;
      }
      _startReady = true;
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flush();
    _pageCtl?.dispose();
    super.dispose();
  }

  void _onPicturePage(int i) => _savePosition(EpubPages.position(i));

  void _turn({required bool next}) {
    final c = _pageCtl;
    if (c == null) {
      next ? _controller.next() : _controller.prev();
      return;
    }
    const d = Duration(milliseconds: 280);
    next
        ? c.nextPage(duration: d, curve: Curves.easeOutCubic)
        : c.previousPage(duration: d, curve: Curves.easeOutCubic);
  }

  void _onRelocated(EpubLocation loc) {
    if (loc.startCfi.isEmpty) return;
    _savePosition(loc.startCfi);
  }

  void _savePosition(String cfi) {
    // No setState: nothing on screen shows the position, so a page turn
    // doesn't rebuild the page around the reader.
    BookStore.saveLocalPosition(widget.book.id, cfi);
    _pendingCfi = cfi;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 4), _flush);
  }

  void _flush() {
    final cfi = _pendingCfi;
    if (cfi == null) return;
    _pendingCfi = null;
    ApiService()
        .saveBookProgress(widget.book.id, cfi, 0) // position only
        .then<void>((_) {}, onError: (Object _) {}); // offline: phone copy kept
  }

  void _setFont(int i) {
    ReadingFont.set(i);
    _controller.setFontSize(fontSize: _fontSizes[i]);
  }

  void _showChapters() {
    if (_chapters.isEmpty) return;
    final flat = <(EpubChapter, int)>[];
    void walk(List<EpubChapter> list, int depth) {
      for (final c in list) {
        flat.add((c, depth));
        walk(c.subitems, depth + 1);
      }
    }

    walk(_chapters, 0);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: QC.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, sc) => Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: QSectionTitle('فهرس الكتاب'),
              ),
              Expanded(
                child: ListView.separated(
                  controller: sc,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: flat.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: QC.border),
                  itemBuilder: (_, i) {
                    final (c, depth) = flat[i];
                    return QTap(
                      radius: 12,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _controller.display(cfi: c.href);
                      },
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          8.0 + depth * 16,
                          13,
                          8,
                          13,
                        ),
                        child: Text(
                          c.title.trim(),
                          style: QT.plex(
                            15,
                            w: depth == 0 ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _square(String label, Widget child, VoidCallback? onTap) => Semantics(
    button: true,
    label: label,
    child: QTap(
      radius: 14,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final bottom = MediaQuery.of(context).padding.bottom;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: b.title,
            subtitle: b.author,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_chapters.isNotEmpty) ...[
                  _square(
                    'الفهرس',
                    QIcon(_toc, size: 20, color: QC.brown),
                    _showChapters,
                  ),
                  const SizedBox(width: 8),
                ],
                // Pictures have no text size (pinch to zoom instead).
                if (_pages == null)
                  QFontZoom(
                    index: _font,
                    count: _fontSizes.length,
                    onChanged: _setFont,
                  ),
              ],
            ),
          ),
          Expanded(
            child: SizedBox.expand(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'مقدرناش نفتح الكتاب\n$_error',
                          textAlign: TextAlign.center,
                          style: QT.plex(14, c: QC.muted, h: 1.6),
                        ),
                      ),
                    )
                  : _pages != null
                  ? PictureBook(
                      pages: _pages!,
                      controller: _pageCtl!,
                      onPage: _onPicturePage,
                    )
                  : Stack(
                      children: [
                        if (_startReady && _pages == null)
                          EpubViewer(
                            epubController: _controller,
                            epubSource: _source,
                            initialCfi: _startCfi,
                            initialLocations: _noLocations,
                            displaySettings: EpubDisplaySettings(
                              // Page by page; swipe left/right to turn.
                              flow: EpubFlow.paginated,
                              snap: true,
                              fontSize: _fontSizes[_font].round(),
                              defaultDirection: EpubDefaultDirection.rtl,
                              theme: EpubTheme.custom(
                                backgroundDecoration: BoxDecoration(
                                  color: QC.bg,
                                ),
                                foregroundColor: QC.text,
                                customCss: {
                                  'body': {'line-height': '1.9'},
                                  'p': {'line-height': '1.9'},
                                },
                              ),
                            ),
                            onEpubLoaded: () => setState(() => _loaded = true),
                            onChaptersLoaded: (c) =>
                                setState(() => _chapters = c),
                            onRelocated: _onRelocated,
                            onLoadError: (e) =>
                                setState(() => _error = e.message),
                          ),
                        if (!_loaded)
                          // A page of text while the book opens (covers
                          // the WebView, which is blank until then).
                          Positioned.fill(
                            child: ColoredBox(
                              color: QC.bg,
                              child: QSkeleton.fill(
                                QSkeleton.text(paragraphs: 5),
                                top: 0,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          // Page buttons (swiping works too). No percentage between them.
          Container(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 10 + bottom),
            decoration: BoxDecoration(
              color: QC.surface,
              border: Border(top: BorderSide(color: QC.border)),
            ),
            child: Row(
              children: [
                _square(
                  'الصفحة اللي قبلها',
                  QIcon(
                    '<path d="M9 6l6 6-6 6"/>',
                    size: 20,
                    color: QC.brown,
                    stroke: 2.2,
                  ),
                  _loaded ? () => _turn(next: false) : null,
                ),
                const Spacer(),
                _square(
                  'الصفحة اللي بعدها',
                  QIcon(
                    '<path d="M15 6l-6 6 6 6"/>',
                    size: 20,
                    color: QC.brown,
                    stroke: 2.2,
                  ),
                  _loaded ? () => _turn(next: true) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
