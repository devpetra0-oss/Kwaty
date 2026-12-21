import 'package:flutter/material.dart';
import '../../../data/models/book.dart';
import '../../../data/services/api_service.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'library_widgets.dart';

/// Library.dc.html — الكتب المسيحية.
/// The «كتب الأنبا يوأنس» card and its books come from the API
/// (GET /library/collections, GET /books?collection=).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<BookCollection>? _collections;
  List<Book>? _firstBooks; // books of the first collection
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final api = ApiService();
      final cols = await api.collections();
      List<Book> books = const [];
      if (cols.isNotEmpty && cols.first.booksCount > 0) {
        books = await api.books(collection: cols.first.id, maxPages: 1);
      }
      if (!mounted) return;
      setState(() {
        _collections = cols;
        _firstBooks = books;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _openCollection(BookCollection c, {LibrarySection? section}) =>
      Navigator.of(context)
          .pushNamed(
            Routes.bookCollection,
            arguments: {'collection': c, 'section': section?.id},
          )
          .then((_) => _load());

  void _openBook(Book b) => Navigator.of(
    context,
  ).pushNamed(Routes.book, arguments: {'book': b}).then((_) => _load());

  static const _candle =
      '<path d="M9 21h6M10 21V10h4v11"/><path d="M12 3c1.5 1.8 1.5 3.2 0 4.5-1.5-1.3-1.5-2.7 0-4.5z"/>';
  static const _bookmark = '<path d="M6 3h12v18l-6-4-6 4z"/>';
  static const _search =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>';

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'الكتب المسيحية', subtitle: 'المكتبة الكنسية'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _searchBox(),
                  const SizedBox(height: 16),
                  _liturgyCard(context),
                  const SizedBox(height: 16),
                  ..._collectionCards(),
                  const SizedBox(height: 16),
                  _continueCard(context),
                  ..._firstCollectionBooks(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBox() => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.border, width: 1.5),
    ),
    child: Row(
      children: [
        QIcon.raw(_search, size: 20, color: QC.muted),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            style: QT.plex(15),
            cursorColor: QC.brown,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: 'ابحث باسم الكتاب أو الصلاة',
              hintStyle: QT.plex(15, c: QC.faint),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _chip(
    String t, {
    Color bg = const Color(0x1FFFFFFF),
    Color fg = QC.white,
    FontWeight w = FontWeight.w600,
    VoidCallback? onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      alignment: Alignment.center,
      child: Text(
        t,
        style: QT.plex(12.5, w: w, c: fg),
      ),
    ),
  );

  Widget _liturgyCard(BuildContext context) => QTap(
    radius: 24,
    onTap: () => Navigator.of(context).pushNamed(Routes.churchBooks),
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: QC.brownDark,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          const Positioned(
            left: -20,
            top: -18,
            child: QCross(size: 120, color: QC.white, opacity: 0.07),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: QIcon.raw(_candle, size: 28, color: QC.gold),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الليتورجيا',
                            style: QT.kufi(20, w: FontWeight.w800, c: QC.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'صلوات وتسابيح الكنيسة على مدار السنة',
                            style: QT.plex(
                              12.5,
                              c: QC.adapt(const Color(0xFFEBD3C6)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const QIcon(
                      QI.chevron,
                      size: 22,
                      color: QC.white,
                      stroke: 2,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _chip(
                      'الأجبية',
                      onTap: () =>
                          Navigator.of(context).pushNamed(Routes.agpya),
                    ),
                    _chip(
                      'أسبوع الآلام',
                      onTap: () =>
                          Navigator.of(context).pushNamed(Routes.holyWeek),
                    ),
                    _chip(
                      'كيهك',
                      onTap: () =>
                          Navigator.of(context).pushNamed(Routes.kiahk),
                    ),
                    _chip(
                      '٣ كتب',
                      bg: QC.gold,
                      fg: QC.brownDark,
                      w: FontWeight.w800,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _continueCard(BuildContext context) => QCard(
    onTap: () => Navigator.of(context).pushNamed(Routes.agpya),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: QC.greenSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: QIcon.raw(_bookmark, size: 22, color: QC.green),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'كمّل: صلوات الأجبية',
                      style: QT.plex(14, w: FontWeight.w700),
                    ),
                  ),
                  Text(
                    'صلاة باكر',
                    style: QT.plex(12, w: FontWeight.w700, c: QC.green),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: 0.4,
                  minHeight: 6,
                  backgroundColor: QC.border,
                  color: QC.green,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _collectionCards() {
    final cols = _collections;
    if (_failed) {
      return [
        QCard(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'مقدرناش نجيب الكتب، اتأكد من النت',
                  style: QT.plex(14, c: QC.muted),
                ),
              ),
              QButton.outline(
                label: 'حاول تاني',
                onTap: _load,
                height: 40,
                fontSize: 13,
              ),
            ],
          ),
        ),
      ];
    }
    if (cols == null) {
      return [
        QSkeleton.list(
          count: 2,
          height: 150,
          leading: false,
          padding: EdgeInsets.zero,
        ),
      ];
    }
    return [
      for (var i = 0; i < cols.length; i++) ...[
        if (i > 0) const SizedBox(height: 16),
        CollectionCard(
          collection: cols[i],
          onTap: () => _openCollection(cols[i]),
          onSection: (s) => _openCollection(cols[i], section: s),
        ),
      ],
    ];
  }

  List<Widget> _firstCollectionBooks() {
    final cols = _collections;
    final books = _firstBooks;
    if (cols == null || cols.isEmpty || books == null || books.isEmpty) {
      return const [];
    }
    return [
      const SizedBox(height: 16),
      QSectionTitle(
        'من ${cols.first.name}',
        size: 16,
        action: 'الكل',
        onAction: () => _openCollection(cols.first),
      ),
      const SizedBox(height: 12),
      BookWrap(books: books, onTap: _openBook),
    ];
  }
}
