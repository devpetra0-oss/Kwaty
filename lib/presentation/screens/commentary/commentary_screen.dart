import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/services/bible_api.dart';
import '../../../data/services/bundled_book.dart';
import '../../../data/services/takla_commentary.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../bible/bible_books_screen.dart' show arDigits;

/// Commentary.dc.html — «تفسير الآية» as a bottom sheet over the chapter
/// (the chapter stays visible, dimmed, behind it). The text comes from our
/// API (`GET /bible/verses/{id}`: the commentary, its section and
/// meditation); a book not on the server yet falls back to st-takla.org
/// (القمص تادرس يعقوب ملطي / القمص أنطونيوس فكري). A book shipped with its
/// own commentary (طوبيا) is read from assets/holy.
Future<void> showCommentarySheet(
  BuildContext context, {
  required int bookId,
  required int chapter,
  required int verse,
  required String verseText,
  required String reference,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0x732B1712), // rgba(43,23,18,0.45)
  builder: (ctx) => Directionality(
    textDirection: TextDirection.rtl,
    child: DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.76, // 640 / 844 in the design
      minChildSize: 0.4,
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
        child: CommentaryPanel(
          bookId: bookId,
          chapter: chapter,
          verse: verse,
          verseText: verseText,
          reference: reference,
          scrollController: controller,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  ),
);

/// Full-page version (for the named route); same content as the sheet.
class CommentaryScreen extends StatelessWidget {
  final int bookId;
  final int chapter;
  final int verse;
  final String verseText;
  final String reference;
  const CommentaryScreen({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.verseText,
    required this.reference,
  });

  @override
  Widget build(BuildContext context) => QPage(
    child: CommentaryPanel(
      bookId: bookId,
      chapter: chapter,
      verse: verse,
      verseText: verseText,
      reference: reference,
      onClose: () => Navigator.of(context).maybePop(),
    ),
  );
}

/// The sheet's content, laid out as in Commentary.dc.html.
class CommentaryPanel extends StatefulWidget {
  final int bookId;
  final int chapter;
  final int verse;
  final String verseText;
  final String reference; // e.g. "يوحنا ٣ : ١٦"
  final ScrollController? scrollController;
  final VoidCallback onClose;

  const CommentaryPanel({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.verseText,
    required this.reference,
    required this.onClose,
    this.scrollController,
  });

  @override
  State<CommentaryPanel> createState() => _CommentaryPanelState();
}

class _CommentaryPanelState extends State<CommentaryPanel> {
  static const _kAuthor = 'commentary_author';
  static const _x = '<path d="M6 6l12 12M18 6L6 18"/>';

  final _service = TaklaCommentaryService();
  late final List<TaklaAuthor> _authors = TaklaCommentaryService.authorsFor(
    widget.bookId,
    widget.chapter,
  );
  TaklaAuthor? _author;
  TaklaCommentary? _result;
  String? _error;
  int _seq = 0;

  /// A book shipped with its own commentary (e.g. طوبيا, assets/holy):
  /// shown from there instead of st-takla.org, in the same layout.
  late final bool _local = BundledBook.has(widget.bookId);
  BundledBook? _book;

  /// From our API (false: the book isn't on the server → st-takla.org).
  late bool _api = !_local;
  ApiCommentaryInfo? _apiInfo;
  ApiSection? _section; // its «تأمل» is shown under the commentary

  /// What the body shows (from either source).
  ({int from, List<TaklaParagraph> paragraphs})? _view;

  @override
  void initState() {
    super.initState();
    if (_local) {
      _loadLocal();
      return;
    }
    _loadApi();
  }

  /// No API commentary for this book: st-takla.org, as before.
  void _startTakla() {
    _api = false;
    if (_authors.isEmpty) {
      _error = 'مفيش تفسير متاح للسفر ده لسه';
      return;
    }
    _author = _authors.first;
    SharedPreferences.getInstance()
        .then((p) {
          final saved = p.getString(_kAuthor);
          final a = _authors.where((x) => x.name == saved).firstOrNull;
          if (a != null && mounted) _author = a;
        })
        .catchError((_) {})
        .whenComplete(_load);
  }

  Future<void> _loadLocal() async {
    setState(() {
      _view = null;
      _error = null;
    });
    try {
      final book = await BundledBook.load(widget.bookId);
      final c = book.commentary(widget.chapter, widget.verse);
      if (!mounted) return;
      setState(() {
        _book = book;
        if (c == null) {
          _error = 'مفيش تفسير للآية دي';
        } else {
          _view = c;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'حصلت مشكلة في تحميل التفسير');
    }
  }

  Future<void> _loadApi() async {
    final id = ++_seq;
    setState(() {
      _view = null;
      _error = null;
    });
    try {
      final v = await BibleApi.verse(
        widget.bookId,
        widget.chapter,
        widget.verse,
      );
      final info = await BibleApi.commentaryInfo(
        widget.bookId,
      ).catchError((Object _) => null);
      if (id != _seq || !mounted) return;
      final s = v.section;
      setState(() {
        _apiInfo = info;
        _section = s;
        if (v.commentary.isEmpty) {
          _error = 'مفيش تفسير للآية دي';
          return;
        }
        _view = (
          from: v.commentary
              .map((c) => c.fromVerse > 0 ? c.fromVerse : widget.verse)
              .reduce((a, b) => a < b ? a : b),
          paragraphs: [
            if (s != null && s.title.isNotEmpty)
              TaklaParagraph(s.title, TaklaParagraphKind.heading),
            for (final c in v.commentary)
              for (final line in c.text.split('\n'))
                if (line.trim().isNotEmpty)
                  TaklaParagraph(line.trim(), TaklaParagraphKind.body),
          ],
        );
      });
    } on BibleApiNotFound {
      if (id == _seq && mounted) setState(_startTakla);
    } catch (_) {
      if (id == _seq && mounted) {
        setState(() => _error = 'مقدرناش نجيب التفسير، اتأكد من النت');
      }
    }
  }

  Future<void> _load() async {
    if (_local) return _loadLocal();
    if (_api) return _loadApi();
    final a = _author;
    if (a == null || !mounted) return;
    final id = ++_seq;
    setState(() {
      _result = null;
      _view = null;
      _error = null;
    });
    try {
      final r = await _service.verse(
        a,
        widget.bookId,
        widget.chapter,
        widget.verse,
      );
      if (id == _seq && mounted) {
        setState(() {
          _result = r;
          _view = (from: r.fromVerse, paragraphs: r.paragraphs);
        });
      }
    } on TaklaException catch (e) {
      if (id == _seq && mounted) setState(() => _error = e.message);
    } catch (_) {
      if (id == _seq && mounted) {
        setState(() => _error = 'حصلت مشكلة في تحميل التفسير');
      }
    }
  }

  void _pick(int i) {
    final a = _authors[i];
    if (a == _author) return;
    _author = a;
    SharedPreferences.getInstance()
        .then((p) => p.setString(_kAuthor, a.name))
        .catchError((_) => false);
    _load();
  }

  Future<void> _openSite() async {
    final a = _author;
    final url =
        _result?.pageUrl ??
        (a == null
            ? null
            : TaklaCommentaryService.chapterUrl(
                a,
                widget.bookId,
                widget.chapter,
                widget.verse,
              ));
    if (url == null) return;
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!ok && mounted) qToast(context, 'مقدرناش نفتح الموقع');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + bottom),
      children: [
        // handle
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
        _header(),
        const SizedBox(height: 14),
        _quote(),
        if (!_api && _authors.length > 1) ...[
          const SizedBox(height: 14),
          QSegmented(
            items: [for (final a in _authors) 'تفسير ${a.shortName}'],
            index: _author == null ? 0 : _authors.indexOf(_author!),
            onChanged: _pick,
          ),
        ],
        const SizedBox(height: 14),
        ..._body(),
        const SizedBox(height: 14),
        if (_local
            ? _book != null
            : _api
            ? _apiInfo != null && _view != null
            : _author != null)
          _source(),
      ],
    );
  }

  Widget _header() => Row(
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: QC.green,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: const QIcon(QI.bulb, size: 22, color: QC.white),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تفسير الآية', style: QT.kufi(18, w: FontWeight.w800)),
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
  );

  /// Tan blockquote with the 3px gold edge on the start (right) side.
  Widget _quote() => ClipRRect(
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(
              widget.verseText,
              style: QT.amiri(17, c: QC.brown, h: 1.8),
            ),
          ),
        ],
      ),
    ),
  );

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
              if (!_local && (_api || _author != null)) ...[
                const SizedBox(height: 14),
                QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
              ],
            ],
          ),
        ),
      ];
    }
    final r = _view;
    if (r == null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: QSkeleton.lines(6, lineHeight: 15, gap: 14),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            _local || _api
                ? 'بنجيب التفسير…'
                : 'بنجيب التفسير من موقع الأنبا تكلا…',
            style: QT.plex(13, c: QC.muted),
          ),
        ),
      ];
    }
    return [
      if (r.from < widget.verse)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'المفسّر بيشرح الآية دي مع الآيات من ${arDigits(r.from)}',
            style: QT.plex(12.5, c: QC.muted),
          ),
        ),
      for (final p in r.paragraphs) _paragraph(p),
      if (_api && (_section?.meditation.isNotEmpty ?? false))
        _meditation(_section!.meditation),
    ];
  }

  /// The section's «تأمل» (from the API), in a soft green card.
  Widget _meditation(String text) => Container(
    margin: const EdgeInsets.only(top: 4, bottom: 4),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    decoration: BoxDecoration(
      color: QC.greenPale,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.greenBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            QIcon(QI.candle, size: 18, color: QC.greenDark),
            const SizedBox(width: 6),
            Text('تأمل', style: QT.kufi(14, c: QC.greenDark)),
          ],
        ),
        const SizedBox(height: 6),
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SelectableText(
                line.trim(),
                style: QT.plex(15, h: 1.9, c: QC.greenText),
              ),
            ),
      ],
    ),
  );

  Widget _paragraph(TaklaParagraph p) {
    switch (p.kind) {
      case TaklaParagraphKind.verse:
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: QC.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: QC.border),
          ),
          child: SelectableText(
            p.text,
            style: QT.amiri(16, w: FontWeight.w700, c: QC.brown, h: 1.8),
          ),
        );
      case TaklaParagraphKind.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(p.text, style: QT.kufi(14, c: QC.brown)),
        );
      case TaklaParagraphKind.attribution:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              '— ${p.text}',
              style: QT.plex(13, w: FontWeight.w700, c: QC.amber),
            ),
          ),
        );
      case TaklaParagraphKind.body:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SelectableText(p.text, style: QT.plex(15, h: 1.95)),
        );
    }
  }

  /// "مصدر التفسير: …" line from the design, with a link to the full page
  /// (a bundled book: its commentary's title and authors, no link).
  Widget _source() => _local
      ? Text(
          'مصدر التفسير: ${_book!.work} · ${_book!.author}',
          style: QT.plex(12, c: QC.muted),
        )
      : _api
      ? Text(
          'مصدر التفسير: ${[_apiInfo!.title, _apiInfo!.author].where((s) => s.isNotEmpty).join(' · ')}',
          style: QT.plex(12, c: QC.muted),
        )
      : Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            Text(
              'مصدر التفسير: موقع الأنبا تكلا هيمانوت · ${_author!.fullName}',
              style: QT.plex(12, c: QC.muted),
            ),
            GestureDetector(
              onTap: _openSite,
              child: Text(
                'اقرأ كامل على الموقع',
                style: QT
                    .plex(12, w: FontWeight.w700, c: QC.green)
                    .copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: QC.green,
                    ),
              ),
            ),
          ],
        );
}
