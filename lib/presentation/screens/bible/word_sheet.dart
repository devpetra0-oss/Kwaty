// معنى كلمة في الآية (from the API) — same look as «تفسير الآية».
import 'package:flutter/material.dart';
import '../../../data/services/verse_words.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

Future<void> showWordSheet(
  BuildContext context,
  String word, {
  required int bookId,
  required int chapter,
  required int verse,
  required String reference,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0x732B1712),
  builder: (ctx) => Directionality(
    textDirection: TextDirection.rtl,
    child: DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: QC.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Color(0x332B1712),
              blurRadius: 30,
              offset: Offset(0, -10),
            ),
          ],
        ),
        child: WordPanel(
          word: word,
          bookId: bookId,
          chapter: chapter,
          verse: verse,
          reference: reference,
          scrollController: controller,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  ),
);

class WordPanel extends StatefulWidget {
  const WordPanel({
    super.key,
    required this.word,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.reference,
    required this.onClose,
    this.scrollController,
  });

  final String word; // as written in the verse
  final int bookId, chapter, verse; // where it was tapped
  final String reference; // the verse, e.g. «عوبديا ١ : ١»
  final VoidCallback onClose;
  final ScrollController? scrollController;

  @override
  State<WordPanel> createState() => _WordPanelState();
}

class _WordPanelState extends State<WordPanel> {
  static const _x = '<path d="M6 6l12 12M18 6L6 18"/>';

  WordMeaning? _meaning;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final m = await VerseWords.meaning(
        widget.bookId,
        widget.chapter,
        widget.verse,
        widget.word,
      );
      if (mounted) setState(() => _meaning = m);
    } on WordMeaningMissing {
      if (mounted) setState(() => _error = 'مفيش معنى للكلمة دي لسه');
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'مقدرناش نجيب المعنى، اتأكد من النت');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + bottom),
      children: [
        Center(
          child: Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0xFFD9C9B4),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: QC.green,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: const QIcon(QI.books, size: 22, color: QC.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('معنى الكلمة', style: QT.kufi(18, w: FontWeight.w800)),
                  Text(
                    widget.reference,
                    style: QT.plex(13, w: FontWeight.w700, c: QC.green),
                  ),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: 'إغلاق',
              child: QTap(
                radius: 12,
                onTap: widget.onClose,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: QC.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: QC.border),
                  ),
                  alignment: Alignment.center,
                  child: QIcon(_x, size: 18, color: QC.text, stroke: 2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // The word, in the tan quote box with the gold edge.
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            color: QC.tan,
            child: Stack(
              children: [
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  child: SizedBox(width: 3, child: ColoredBox(color: QC.gold)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    widget.word,
                    style: QT.amiri(22, w: FontWeight.w700, c: QC.brown),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ..._body(),
      ],
    );
  }

  List<Widget> _body() {
    if (_error != null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: QT.plex(15, w: FontWeight.w600, c: QC.muted),
              ),
              const SizedBox(height: 14),
              QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
            ],
          ),
        ),
      ];
    }
    final m = _meaning;
    if (m == null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: QSkeleton.lines(6, lineHeight: 15, gap: 14),
        ),
      ];
    }
    return [
      for (final l in m.definition.split('\n'))
        if (l.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SelectableText(l.trim(), style: QT.plex(15, h: 1.95)),
          ),
      if (m.source.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text('المصدر: ${m.source}', style: QT.plex(12, c: QC.muted)),
      ],
    ];
  }
}
