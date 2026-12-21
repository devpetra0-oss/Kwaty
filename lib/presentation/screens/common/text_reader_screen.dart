import 'package:flutter/material.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

/// One titled block of church text.
class ReaderSection {
  final String title;
  final String text;
  const ReaderSection(this.title, this.text);
}

/// Long-form reading (Agpya hour, saint's life, Difnar) in the same style as
/// the Bible chapter screen: Amiri text, "أ أ" size toggle, and a contents
/// sheet to jump between sections.
class TextReaderScreen extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? intro;

  /// Either [sections] or [load] must be given.
  final List<ReaderSection>? sections;
  final Future<List<ReaderSection>> Function()? load;

  const TextReaderScreen({
    super.key,
    required this.title,
    this.subtitle,
    this.intro,
    this.sections,
    this.load,
  }) : assert(sections != null || load != null);

  @override
  State<TextReaderScreen> createState() => _TextReaderScreenState();
}

class _TextReaderScreenState extends State<TextReaderScreen>
    with ReadingFontListener {
  static const _fontSizes = QT.readingSizes; // same as the Bible
  static const _list =
      '<path d="M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"/>';
  int get _fontIndex => ReadingFont.level.value; // shared, remembered

  List<ReaderSection>? _sections;
  bool _failed = false;
  final _scroll = ScrollController();
  final _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _sections = widget.sections;
    if (_sections == null) _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final s = await widget.load!();
      if (mounted) setState(() => _sections = s);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _jumpTo(int i) {
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  void _showContents() {
    final sections = _sections!;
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
          builder: (_, controller) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: QSectionTitle('المحتويات'),
              ),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: sections.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: QC.border),
                  itemBuilder: (_, i) => QTap(
                    radius: 12,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _jumpTo(i),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            child: Text(
                              _ar(i + 1),
                              style: QT.plex(
                                13,
                                w: FontWeight.w700,
                                c: QC.amber,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              sections[i].title,
                              style: QT.plex(15, w: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _ar(int n) {
    const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  Widget _square(String label, Widget child, VoidCallback onTap) => Semantics(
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
    final sections = _sections;
    final many = (sections?.length ?? 0) > 1;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: widget.title,
            subtitle: widget.subtitle,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (many) ...[
                  _square(
                    'المحتويات',
                    QIcon(_list, size: 20, color: QC.brown),
                    _showContents,
                  ),
                  const SizedBox(width: 8),
                ],
                QFontZoom(
                  index: _fontIndex,
                  count: _fontSizes.length,
                  onChanged: ReadingFont.set,
                ),
              ],
            ),
          ),
          Expanded(child: _body(sections)),
        ],
      ),
    );
  }

  Widget _body(List<ReaderSection>? sections) {
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('مقدرناش نفتح النص', style: QT.plex(15, c: QC.muted)),
            const SizedBox(height: 14),
            QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
          ],
        ),
      );
    }
    if (sections == null) {
      return QSkeleton.fill(QSkeleton.text(), top: 0);
    }
    while (_keys.length < sections.length) {
      _keys.add(GlobalKey());
    }
    final size = _fontSizes[_fontIndex];
    final bottom = MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.intro != null) ...[
            QCard(
              color: QC.peach,
              borderColor: QC.goldSoft,
              child: Text(
                widget.intro!,
                style: QT.plex(14, c: QC.cocoa, h: 1.7),
              ),
            ),
            const SizedBox(height: 18),
          ],
          for (var i = 0; i < sections.length; i++)
            Padding(
              key: _keys[i],
              padding: const EdgeInsets.only(bottom: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sections[i].title.isNotEmpty) ...[
                    Row(
                      children: [
                        const QCross(size: 14),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sections[i].title,
                            style: QT.kufi(17, w: FontWeight.w800, c: QC.brown),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  SelectableText(sections[i].text, style: QT.reading(size)),
                ],
              ),
            ),
          const Center(child: QCross(size: 22)),
        ],
      ),
    );
  }
}
