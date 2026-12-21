import 'dart:io';
import 'package:flutter/material.dart';
import '../../design/q_kit.dart';

/// A book whose pages are pictures (see EpubPages): one page per screen,
/// swiped like a real Arabic book (the next page comes from the left),
/// pinch to zoom. Native widgets, so it opens and turns at once.
class PictureBook extends StatefulWidget {
  const PictureBook({
    super.key,
    required this.pages,
    required this.controller,
    required this.onPage,
  });

  final List<File> pages;
  final PageController controller;
  final ValueChanged<int> onPage;

  @override
  State<PictureBook> createState() => _PictureBookState();
}

class _PictureBookState extends State<PictureBook> {
  bool _zoomed = false; // while zoomed, a swipe moves the page, not turns it
  final _zoom = <int, TransformationController>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preload(widget.controller.initialPage);
  }

  @override
  void dispose() {
    for (final z in _zoom.values) {
      z.dispose();
    }
    super.dispose();
  }

  /// The pages next to [i] are decoded ahead, so turning never waits.
  void _preload(int i) {
    for (final j in [i - 1, i + 1, i + 2]) {
      if (j >= 0 && j < widget.pages.length) {
        precacheImage(FileImage(widget.pages[j]), context);
      }
    }
  }

  TransformationController _zoomOf(int i) => _zoom.putIfAbsent(i, () {
    final z = TransformationController();
    z.addListener(() {
      if (i != (widget.controller.page?.round() ?? i)) return;
      final zoomed = z.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
    return z;
  });

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: widget.controller,
    physics: _zoomed
        ? const NeverScrollableScrollPhysics()
        : const PageScrollPhysics(),
    itemCount: widget.pages.length,
    onPageChanged: (i) {
      // Leave every other page at its normal size.
      for (final e in _zoom.entries) {
        if (e.key != i) e.value.value = Matrix4.identity();
      }
      if (_zoomed) setState(() => _zoomed = false);
      _preload(i);
      widget.onPage(i);
    },
    itemBuilder: (_, i) => Semantics(
      label: 'صفحة ${i + 1} من ${widget.pages.length}',
      image: true,
      child: InteractiveViewer(
        transformationController: _zoomOf(i),
        minScale: 1,
        maxScale: 4,
        child: Center(
          child: Image.file(
            widget.pages[i],
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                Text('الصفحة دي مش ظاهرة', style: QT.plex(14, c: QC.muted)),
          ),
        ),
      ),
    ),
  );
}
