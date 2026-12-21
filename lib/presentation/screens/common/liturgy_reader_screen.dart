import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

/// Arabic + Coptic liturgical text (Holy Week hours, Kiahk Psalmody), in the
/// style of the Bible reader: sections with headings, "أ أ" size toggle,
/// contents sheet, and an عربي / قبطي / الاتنين switch (remembered).
class LiturgyReaderScreen extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Future<List<LiturgySection>> Function() load;
  const LiturgyReaderScreen({
    super.key,
    required this.title,
    this.subtitle,
    required this.load,
  });

  @override
  State<LiturgyReaderScreen> createState() => _LiturgyReaderScreenState();
}

class _LiturgyReaderScreenState extends State<LiturgyReaderScreen>
    with ReadingFontListener {
  static const _fontSizes = QT.readingSizes; // same as the Bible
  static const _list =
      '<path d="M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"/>';
  static const _kLang = 'liturgy_lang';
  static const _langs = ['الاتنين', 'عربي', 'قبطي'];

  int get _font => ReadingFont.level.value; // shared, remembered
  int _lang = 0; // 0 both, 1 Arabic, 2 Coptic
  List<LiturgySection>? _sections;
  bool _failed = false;
  final _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _load();
    SharedPreferences.getInstance()
        .then((p) {
          final v = p.getInt(_kLang);
          if (v != null && mounted) setState(() => _lang = v.clamp(0, 2));
        })
        .catchError((_) {});
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final s = await widget.load();
      if (mounted) setState(() => _sections = s);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _setLang(int i) {
    setState(() => _lang = i);
    SharedPreferences.getInstance()
        .then((p) => p.setInt(_kLang, i))
        .catchError((_) => false);
  }

  bool get _hasCoptic =>
      _sections?.any((s) => s.lines.any((l) => _has(l.co))) ?? false;

  static bool _has(String? s) => s != null && s.trim().isNotEmpty;

  /// The old data marks responses with a leading "#".
  static String _tidy(String s) =>
      s.replaceAll(RegExp(r'^#\s*', multiLine: true), '');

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
          builder: (_, sc) => Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: QSectionTitle('المحتويات'),
              ),
              Expanded(
                child: ListView.separated(
                  controller: sc,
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
                      child: Text(
                        sections[i].title,
                        style: QT.plex(15, w: FontWeight.w600),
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
    final many = (_sections?.length ?? 0) > 1;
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
                  index: _font,
                  count: _fontSizes.length,
                  onChanged: ReadingFont.set,
                ),
              ],
            ),
          ),
          if (_hasCoptic)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: QSegmented(
                items: _langs,
                index: _lang,
                onChanged: _setLang,
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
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
    final sections = _sections;
    if (sections == null) {
      return QSkeleton.fill(QSkeleton.text(), top: 0);
    }
    while (_keys.length < sections.length) {
      _keys.add(GlobalKey());
    }
    final size = _fontSizes[_font];
    final showAr = _lang != 2 || !_hasCoptic;
    final showCo = _lang != 1 && _hasCoptic;
    final bottom = MediaQuery.of(context).padding.bottom;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + bottom),
      itemCount: sections.length + 1,
      itemBuilder: (_, i) {
        if (i == sections.length) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: QCross(size: 22)),
          );
        }
        final s = sections[i];
        final lines = s.lines.where(
          (l) => (showAr && _has(l.ar)) || (showCo && _has(l.co)),
        );
        return Padding(
          key: _keys[i],
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.title.isNotEmpty) ...[
                Row(
                  children: [
                    const QCross(size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.title,
                        style: QT.kufi(17, w: FontWeight.w800, c: QC.brown),
                      ),
                    ),
                  ],
                ),
                if (s.subtitle != null && s.subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 22,
                      top: 2,
                    ),
                    child: Text(s.subtitle!, style: QT.plex(13, c: QC.muted)),
                  ),
                const SizedBox(height: 10),
              ],
              if (lines.isEmpty)
                Text(
                  'الجزء ده مش متاح باللغة دي',
                  style: QT.plex(13, c: QC.faint),
                ),
              for (final l in lines) _line(l, size, showAr, showCo),
            ],
          ),
        );
      },
    );
  }

  Widget _line(LiturgyLine l, double size, bool showAr, bool showCo) {
    final ar = showAr && _has(l.ar);
    final co = showCo && _has(l.co);
    final both = ar && co;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: both
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
          : EdgeInsets.zero,
      decoration: both
          ? BoxDecoration(
              color: QC.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: QC.border),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (co)
            Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                _tidy(l.co!),
                style: QT.coptic(size + 2, c: QC.cocoa, h: 1.6),
              ),
            ),
          if (both)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, color: QC.border),
            ),
          if (ar) SelectableText(_tidy(l.ar!), style: QT.reading(size)),
        ],
      ),
    );
  }
}
