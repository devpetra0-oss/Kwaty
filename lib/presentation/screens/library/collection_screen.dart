import 'package:flutter/material.dart';
import '../../../data/models/book.dart';
import '../../../data/services/api_service.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'library_widgets.dart';

/// All books of a collection (ركن), e.g. «كتب الأنبا يوأنس», with its
/// sections as filters. Built in the design's visual language.
class CollectionScreen extends StatefulWidget {
  final BookCollection collection;
  final int? sectionId;
  const CollectionScreen({super.key, required this.collection, this.sectionId});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  late int? _section = widget.sectionId;
  List<Book>? _books;
  bool _failed = false;
  bool _aboutOpen = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final b = await ApiService().books(collection: widget.collection.id);
      if (mounted) setState(() => _books = b);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _openBook(Book b) => Navigator.of(
    context,
  ).pushNamed(Routes.book, arguments: {'book': b}).then((_) => _load());

  @override
  Widget build(BuildContext context) {
    final c = widget.collection;
    return QPage(
      child: Column(
        children: [
          QHeader(title: c.name, subtitle: 'المكتبة الكنسية'),
          Expanded(
            child: RefreshIndicator(
              color: QC.brown,
              onRefresh: _load,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    sliver: SliverList.list(
                      children: [
                        _about(c),
                        const SizedBox(height: 16),
                        _filters(c),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                  ..._grid(),
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _about(BookCollection c) {
    final desc = c.description;
    final long = desc != null && desc.isNotEmpty && desc != c.subtitle;
    return QCard(
      onTap: long ? () => setState(() => _aboutOpen = !_aboutOpen) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CollectionImage(url: c.imageUrl, size: 72, radius: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: QT.kufi(18, w: FontWeight.w800)),
                    if (c.subtitle != null && c.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.subtitle!,
                        style: QT.plex(13, c: QC.muted, h: 1.5),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      booksLabel(c.booksCount),
                      style: QT.plex(12.5, w: FontWeight.w700, c: QC.green),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (long) ...[
            const SizedBox(height: 12),
            Text(
              desc,
              maxLines: _aboutOpen ? null : 2,
              overflow: _aboutOpen ? null : TextOverflow.ellipsis,
              style: QT.plex(13.5, c: QC.cocoa, h: 1.7),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filters(BookCollection c) {
    Widget chip(String label, int? id, int count) {
      final on = _section == id;
      return GestureDetector(
        onTap: () => setState(() => _section = id),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? QC.brown : QC.surface,
            borderRadius: BorderRadius.circular(999),
            border: on ? null : Border.all(color: QC.border),
          ),
          alignment: Alignment.center,
          child: Text(
            '$label · ${arNum(count)}',
            style: QT.plex(13, w: FontWeight.w600, c: on ? QC.white : QC.text),
          ),
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip('الكل', null, c.booksCount),
          for (final s in c.sections) ...[
            const SizedBox(width: 8),
            chip(s.name, s.id, s.booksCount),
          ],
        ],
      ),
    );
  }

  List<Widget> _grid() {
    Widget center(Widget w) => SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Align(alignment: Alignment.topCenter, child: w),
      ),
    );
    if (_failed) {
      return [
        center(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مقدرناش نجيب الكتب، اتأكد من النت',
                style: QT.plex(15, c: QC.muted),
              ),
              const SizedBox(height: 14),
              QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
            ],
          ),
        ),
      ];
    }
    final all = _books;
    if (all == null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: QSkeleton.covers(count: 6, coverHeight: 150),
          ),
        ),
      ];
    }
    final books = _section == null
        ? all
        : all.where((b) => b.category?.id == _section).toList();
    if (books.isEmpty) {
      return [
        center(
          Text(
            'مفيش كتب في القسم ده لسه',
            style: QT.plex(15, w: FontWeight.w600, c: QC.muted),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverToBoxAdapter(
          child: BookWrap(books: books, onTap: _openBook),
        ),
      ),
    ];
  }
}
