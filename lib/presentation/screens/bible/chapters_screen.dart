// Chapters.dc.html — اختيار الأصحاح.
import 'package:flutter/material.dart';
import '../../../data/services/bible_db.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'bible_books_screen.dart';
import 'bible_screen.dart';

class ChaptersScreen extends StatefulWidget {
  final int bookId;
  final String bookName;
  final int chaptersCount;
  const ChaptersScreen({
    super.key,
    required this.bookId,
    required this.bookName,
    this.chaptersCount = 21,
  });

  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen> {
  static const _check = '<path d="M5 12l5 5 9-10"/>';
  static const _bookmark = '<path d="M6 3h12v18l-6-4-6 4z"/>';

  int get bookId => widget.bookId;
  String get bookName => widget.bookName;
  /// The book's chapter numbers (1…n, or e.g. 10–16 for تتمة أستير).
  List<int> get _list =>
      bibleBookById(bookId)?.chapterList ??
      [for (var i = 1; i <= widget.chaptersCount; i++) i];
  int get chaptersCount => _list.length;

  // My progress in this book (user_data.db).
  Set<int> _read = {};
  ReadingPosition? _pos;

  /// "وقفت هنا": the saved position, else the first chapter not read yet.
  int get _current {
    final p = _pos, list = _list;
    if (p != null && list.contains(p.chapter)) return p.chapter;
    for (final i in list) {
      if (!_read.contains(i)) return i;
    }
    return list.isEmpty ? 1 : list.first;
  }

  int get _readCount => _read.where(_list.contains).length;

  @override
  void initState() {
    super.initState();
    ReadingDb.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await ReadingDb.readChapters(bookId);
      final p = await ReadingDb.positionIn(bookId);
      if (!mounted) return;
      setState(() {
        _read = r;
        _pos = p;
      });
    } catch (_) {}
  }

  void _open(BuildContext context, int chapter, {int? verse}) {
    Navigator.of(context).pushNamed(
      Routes.chapter,
      arguments: {
        'bookId': bookId,
        'bookName': bookName,
        'chapter': chapter,
        'verse': ?verse,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = bibleBookById(bookId);
    final psalms = book?.isPsalms ?? false;
    final pos = _pos;
    final atVerse = pos != null && pos.chapter == _current ? pos.verse : null;
    final allDone = chaptersCount > 0 && _readCount >= chaptersCount;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: bookName,
            subtitle:
                book?.note ?? chaptersPhrase(chaptersCount, psalms: psalms),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (BibleDb.hasText(bookId))
                    ContinueReadingCard(
                      title: allDone
                          ? 'خلصت السفر كله، برافو!'
                          : pos == null && _readCount == 0
                          ? 'ابدأ من الأصحاح الأول'
                          : 'الأصحاح ${arabicOrdinal(_current)}${atVerse != null && atVerse > 1 ? ' · آية ${arDigits(atVerse)}' : ''}',
                      progressLabel:
                          'قريت ${arDigits(_readCount)} من ${arDigits(chaptersCount)}',
                      progress: chaptersCount == 0
                          ? 0
                          : _readCount / chaptersCount,
                      onTap: () => _open(context, _current, verse: atVerse),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const QCross(size: 14),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('اختار الأصحاح', style: QT.kufi(17)),
                      ),
                      _legend(QC.greenSoft, null, 'اتقرا'),
                      const SizedBox(width: 12),
                      _legend(QC.brown, null, 'وقفت هنا'),
                      const SizedBox(width: 12),
                      _legend(QC.surface, QC.border, 'لسه'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, c) {
                      final w = (c.maxWidth - 40) / 5;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final i in _list)
                            SizedBox(width: w, child: _cell(context, i)),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color fill, Color? border, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(4),
          border: border == null ? null : Border.all(color: border),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: QT.plex(12, c: QC.muted)),
    ],
  );

  Widget _cell(BuildContext context, int i) {
    final read = _read.contains(i);
    final current = i == _current;
    final label = arDigits(i);
    final Widget box;
    if (current) {
      box = Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 58,
            decoration: BoxDecoration(
              color: QC.brown,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: QC.brown.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: QT.kufi(20, w: FontWeight.w800, c: QC.white),
            ),
          ),
          Positioned(
            top: -6,
            left: -6,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: QC.gold,
                shape: BoxShape.circle,
                border: Border.all(color: QC.bg, width: 2),
              ),
              alignment: Alignment.center,
              child: const QIcon(
                _bookmark,
                size: 12,
                color: QC.white,
                stroke: 2.4,
              ),
            ),
          ),
        ],
      );
    } else if (read) {
      box = Container(
        height: 58,
        decoration: BoxDecoration(
          color: QC.greenSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                label,
                style: QT.kufi(20, w: FontWeight.w800, c: QC.greenDark),
              ),
            ),
            Positioned(
              bottom: 6,
              left: 7,
              child: QIcon(_check, size: 12, color: QC.green, stroke: 3),
            ),
          ],
        ),
      );
    } else {
      box = Container(
        height: 58,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: Text(label, style: QT.kufi(20)),
      );
    }
    return Semantics(
      button: true,
      label:
          'الأصحاح $label${read
              ? ' — اتقرا'
              : current
              ? ' — وقفت هنا'
              : ''}',
      child: QTap(radius: 16, onTap: () => _open(context, i), child: box),
    );
  }
}
