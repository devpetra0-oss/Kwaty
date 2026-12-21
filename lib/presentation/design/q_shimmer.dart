import 'package:flutter/material.dart';
import 'q_kit.dart';

/// Loading placeholders: grey shapes in the layout of what's coming, with a
/// soft light sweeping across them (shimmer). Used instead of spinners
/// wherever content is loading; a spinner stays only inside a button that is
/// busy (e.g. sending).
///
///   QSkeleton.text()    a page of reading text (Agpeya, prayers, chapter…)
///   QSkeleton.lines(4)  a few lines (a verse, a short note)
///   QSkeleton.list()    a list of cards (hymns, saved verses, questions…)
///   QSkeleton.tiles()   two-per-row tiles (Bible books)
///   QSkeleton.covers()  book covers (library)
class QShimmer extends StatefulWidget {
  const QShimmer({super.key, required this.child});

  /// Shapes painted in any opaque colour (see [QBone]); the shimmer paints
  /// over them.
  final Widget child;

  static Color get base => QC.adapt(const Color(0xFFEFE5D6));
  static Color get highlight => QC.adapt(const Color(0xFFFBF6EE));

  @override
  State<QShimmer> createState() => _QShimmerState();
}

class _QShimmerState extends State<QShimmer>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The light moves the way the text is read (right → left in Arabic).
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: 'بيحمّل',
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            child: widget.child,
            builder: (_, child) {
              final t = rtl ? 1 - _c.value : _c.value;
              return ShaderMask(
                blendMode: BlendMode.srcATop,
                shaderCallback: (r) => LinearGradient(
                  colors: [QShimmer.base, QShimmer.highlight, QShimmer.base],
                  stops: const [0.35, 0.5, 0.65],
                  transform: _Slide(t * 2 - 1),
                ).createShader(r),
                child: child,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.by);
  final double by; // -1 … 1 of the width

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * by, 0, 0);
}

/// One placeholder shape.
class QBone extends StatelessWidget {
  const QBone({super.key, this.width, this.height = 14, this.radius = 7});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: QShimmer.base,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Ready-made placeholders for the app's kinds of content.
class QSkeleton {
  QSkeleton._();

  /// A whole-page placeholder: [child] from the top, cut at the bottom
  /// (never overflows, doesn't scroll).
  static Widget fill(Widget child, {double top = 16}) => SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.only(top: top),
    child: child,
  );

  /// [count] lines of text; the last one shorter, like a paragraph's end.
  static Widget lines(
    int count, {
    double lineHeight = 14,
    double gap = 12,
    bool shimmer = true,
  }) {
    const widths = [1.0, 0.94, 0.98, 0.9, 0.96];
    // Widths as fractions (no LayoutBuilder: some screens measure this
    // placeholder's intrinsic height, which LayoutBuilder can't give).
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) SizedBox(height: gap),
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: i == count - 1 ? 0.6 : widths[i % widths.length],
            child: QBone(height: lineHeight),
          ),
        ],
      ],
    );
    return shimmer ? QShimmer(child: body) : body;
  }

  /// A page of reading text: a title, then paragraphs.
  static Widget text({
    int paragraphs = 4,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 24, 20, 0),
    bool title = true,
  }) => QShimmer(
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title) ...[
            const Center(child: QBone(width: 150, height: 20, radius: 10)),
            const SizedBox(height: 26),
          ],
          for (var p = 0; p < paragraphs; p++) ...[
            if (p > 0) const SizedBox(height: 22),
            lines(p.isEven ? 4 : 3, lineHeight: 15, gap: 13, shimmer: false),
          ],
        ],
      ),
    ),
  );

  /// A list of cards: an icon tile, a title and a subtitle.
  static Widget list({
    int count = 6,
    double height = 72,
    bool leading = true,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 20),
  }) => QShimmer(
    child: Padding(
      padding: padding,
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _card(height, leading, i),
          ],
        ],
      ),
    ),
  );

  static Widget _card(double height, bool leading, int i) => Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      border: Border.all(color: QShimmer.base, width: 1.5),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        if (leading) ...[
          QBone(width: height * 0.56, height: height * 0.56, radius: 12),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: i.isEven ? 0.7 : 0.55,
                child: const QBone(height: 14),
              ),
              const SizedBox(height: 9),
              FractionallySizedBox(
                widthFactor: i.isEven ? 0.45 : 0.6,
                child: const QBone(height: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// Two tiles per row (e.g. the Bible's books).
  static Widget tiles({int rows = 6, double height = 56}) => QShimmer(
    child: Column(
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: QBone(height: height, radius: 14)),
              const SizedBox(width: 8),
              Expanded(child: QBone(height: height, radius: 14)),
            ],
          ),
        ],
      ],
    ),
  );

  /// Book covers with a title line under each, [perRow] in a row.
  static Widget covers({
    int count = 6,
    int perRow = 3,
    double coverHeight = 148,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 20),
  }) => QShimmer(
    child: Padding(
      padding: padding,
      child: Column(
        children: [
          for (var r = 0; r < (count / perRow).ceil(); r++) ...[
            if (r > 0) const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < perRow; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        QBone(height: coverHeight, radius: 12),
                        const SizedBox(height: 8),
                        const QBone(height: 12),
                        const SizedBox(height: 6),
                        const FractionallySizedBox(
                          widthFactor: 0.6,
                          child: QBone(height: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    ),
  );

  /// A row of round-cornered squares with a caption (e.g. collections).
  static Widget strip({int count = 4, double size = 84}) => QShimmer(
    child: SizedBox(
      height: size + 26,
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Column(
              children: [
                QBone(width: size, height: size, radius: 18),
                const SizedBox(height: 8),
                QBone(width: size * 0.7, height: 11),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
