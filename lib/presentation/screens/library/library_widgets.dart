import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../data/models/book.dart';
import '../../design/q_kit.dart';

String arNum(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}

/// "١٢ كتاب" / "كتاب واحد" / "كتابين"
String booksLabel(int n) => switch (n) {
  0 => 'مفيش كتب لسه',
  1 => 'كتاب واحد',
  2 => 'كتابين',
  < 11 => '${arNum(n)} كتب',
  _ => '${arNum(n)} كتاب',
};

const _gradients = [
  (Color(0xFF6E2A16), Color(0xFF3A140B)),
  (Color(0xFF4C7A1C), Color(0xFF2E4C10)),
  (Color(0xFF9A6A1C), Color(0xFF5C3A0E)),
];

/// Book cover from the server, or the design's drawn cover while loading /
/// when the book has none.
class BookCoverView extends StatelessWidget {
  final Book book;
  final double height;
  final double radius;
  const BookCoverView({
    super.key,
    required this.book,
    this.height = 148,
    this.radius = 14,
  });

  Widget _drawn() {
    final (a, b) = _gradients[book.id % _gradients.length];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.34, -1),
          end: const Alignment(0.34, 1),
          colors: [a, b],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: LayoutBuilder(
        builder: (_, c) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const QCross(size: 26),
            const SizedBox(height: 10),
            // The whole name: a long one gets a bit smaller to fit the
            // cover, never cut with dots.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: c.maxWidth,
                  child: Text(
                    book.title,
                    textAlign: TextAlign.center,
                    style: QT.kufi(12, w: FontWeight.w700, c: QC.white, h: 1.5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = book.coverUrl;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x262B1712),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url == null)
            _drawn()
          else
            CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => _drawn(),
              errorWidget: (_, _, _) => _drawn(),
            ),
          // spine shade, as in the design
          const Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: 8,
            child: ColoredBox(color: Color(0x2E000000)),
          ),
        ],
      ),
    );
  }
}

/// Books in rows of [perRow], as many rows as there are books. Every book in
/// a row has the same width and its cover starts at the same line; a long
/// name just makes its row taller.
class BookWrap extends StatelessWidget {
  final List<Book> books;
  final void Function(Book) onTap;
  final int perRow;
  final double coverHeight;
  const BookWrap({
    super.key,
    required this.books,
    required this.onTap,
    this.perRow = 3,
    this.coverHeight = 148,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var r = 0; r * perRow < books.length; r++) ...[
        if (r > 0) const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < perRow; c++) ...[
              if (c > 0) const SizedBox(width: 12),
              Expanded(
                child: r * perRow + c < books.length
                    ? BookTile(
                        book: books[r * perRow + c],
                        coverHeight: coverHeight,
                        onTap: () => onTap(books[r * perRow + c]),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ],
    ],
  );
}

/// Cover + full title + author — the design's book item.
class BookTile extends StatelessWidget {
  static const _titleHeight = 1.55;
  static const _titleLines = 13 * _titleHeight * 2;

  final Book book;
  final VoidCallback onTap;
  final double coverHeight;
  const BookTile({
    super.key,
    required this.book,
    required this.onTap,
    this.coverHeight = 148,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: book.title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BookCoverView(book: book, height: coverHeight),
            const SizedBox(height: 8),
            // The whole name, never cut. Room for two lines is kept even
            // for a short name, so the authors under a row line up.
            // The whole name in two lines at most: a long one gets a
            // smaller size instead of a third line or dots. Two lines'
            // room always, so the authors of a row line up.
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(_titleLines),
              child: FitText(
                book.title,
                maxLines: 2,
                style: QT.plex(13, w: FontWeight.w700, h: _titleHeight),
              ),
            ),
            if (book.author != null && book.author!.isNotEmpty) ...[
              const SizedBox(height: 2),
              FitText(
                book.author!,
                maxLines: 1,
                style: QT.plex(11.5, c: QC.muted, h: 1.5),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Collection image (public URL) in a rounded tile, or the bishop icon.
class CollectionImage extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;
  const CollectionImage({
    super.key,
    required this.url,
    this.size = 54,
    this.radius = 16,
  });

  static const _bishop =
      '<path d="M6 20h12"/><path d="M6 20V10c0-3 3-6 6-7 3 1 6 4 6 7v10"/><path d="M12 7v8M9 10.5h6"/>';

  @override
  Widget build(BuildContext context) {
    final icon = Container(
      color: QC.tan,
      alignment: Alignment.center,
      child: QIcon.raw(_bishop, size: size * 0.52, color: QC.brown),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius)),
      child: url == null
          ? icon
          : CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              placeholder: (_, _) => icon,
              errorWidget: (_, _, _) => icon,
            ),
    );
  }
}

/// The design's «كتب الأنبا يوأنس» card, filled from a collection.
class CollectionCard extends StatelessWidget {
  final BookCollection collection;
  final VoidCallback onTap;
  final void Function(LibrarySection section)? onSection;
  const CollectionCard({
    super.key,
    required this.collection,
    required this.onTap,
    this.onSection,
  });

  @override
  Widget build(BuildContext context) {
    final c = collection;
    return QTap(
      radius: 24,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: QC.border),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -20,
              top: -18,
              child: QCross(size: 120, color: QC.brown, opacity: 0.05),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CollectionImage(url: c.imageUrl),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              style: QT.kufi(18, w: FontWeight.w800),
                            ),
                            if (c.subtitle != null &&
                                c.subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                c.subtitle!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: QT.plex(12.5, c: QC.muted),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      QIcon(QI.chevron, size: 22, color: QC.muted, stroke: 2),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final s in c.sections)
                        GestureDetector(
                          onTap: onSection == null ? null : () => onSection!(s),
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: QC.tan,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.name,
                              style: QT.plex(
                                12.5,
                                w: FontWeight.w700,
                                c: QC.brown,
                              ),
                            ),
                          ),
                        ),
                      Text(
                        booksLabel(c.booksCount),
                        style: QT.plex(12, w: FontWeight.w600, c: QC.faint),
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
  }
}

/// [text] in at most [maxLines] lines, whole: when it doesn't fit at
/// [style]'s size it's set smaller (down to [minSize]) instead of being cut.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 2,
    this.minSize = 8.5,
  });

  final String text;
  final TextStyle style;
  final int maxLines;
  final double minSize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final dir = Directionality.of(context);
      final scaler = MediaQuery.textScalerOf(context);
      var size = style.fontSize ?? 14;
      while (size > minSize) {
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: style.copyWith(fontSize: size),
          ),
          textDirection: dir,
          textScaler: scaler,
          maxLines: maxLines,
        )..layout(maxWidth: c.maxWidth);
        final fits = !tp.didExceedMaxLines;
        tp.dispose();
        if (fits) break;
        size -= 0.5;
      }
      return Text(
        text,
        maxLines: maxLines,
        // Only if even the smallest size is too long (very rare).
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(fontSize: size),
      );
    },
  );
}
