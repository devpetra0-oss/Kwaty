// Chapter.dc.html — قراءة الأصحاح.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../../../data/services/bible_audio.dart';
import '../../../data/services/bible_db.dart';
import '../../../data/services/reading_db.dart';
import '../../../data/services/verse_words.dart';
import '../commentary/commentary_screen.dart' show showCommentarySheet;
import '../../../navigation/app_router.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../../design/route_ready.dart';
import 'bible_books_screen.dart';
import 'word_sheet.dart';

class ChapterContentScreen extends StatefulWidget {
  final int bookId;
  final String bookName;
  final int chapter;

  /// Scroll to this verse on open (e.g. from "كمّل من حيث وقفت").
  final int? initialVerse;
  const ChapterContentScreen({
    super.key,
    required this.bookId,
    required this.bookName,
    required this.chapter,
    this.initialVerse,
  });

  @override
  State<ChapterContentScreen> createState() => _ChapterContentScreenState();
}

class _ChapterContentScreenState extends State<ChapterContentScreen>
    with ReadingFontListener {
  // Text from the local Bible DB (moved from the old app).
  List<BibleVerse>? _verses;
  bool _loadFailed = false;

  String? _textOf(int n) {
    for (final v in _verses ?? const <BibleVerse>[]) {
      if (v.verse == n) return v.text;
    }
    return null;
  }

  /// Words with a meaning (assets/holy), shown coloured and tappable.
  Map<int, List<WordSpan>> _words = const {}; // verse → where they are
  final _wordTaps = <String, TapGestureRecognizer>{};

  Future<void> _loadText() async {
    setState(() => _loadFailed = false);
    try {
      final v = await BibleDb.chapter(widget.bookId, widget.chapter);
      final w = await VerseWords.chapter(widget.bookId, widget.chapter);
      if (!mounted) return;
      // Laying out a whole chapter is heavy: do it after the page has slid
      // in (the loading circle shows meanwhile), so the opening is smooth.
      await routeOpened(context);
      if (!mounted) return;
      setState(() {
        _verses = v;
        _words = {
          for (final x in v)
            if (VerseWords.find(x.text, w) case final s when s.isNotEmpty)
              x.verse: s,
        };
      });
      final target = widget.initialVerse;
      if (target != null && target > 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(target));
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  static const _fontSizes = QT.readingSizes;
  static Color get _badgeBg => QC.adapt(const Color(0xFFF1E6D2));
  static const _check = '<path d="M5 12l5 5 9-10"/>';
  static const _bookmarkIcon = '<path d="M6 3h12v18l-6-4-6 4z"/>';

  int? _selected;
  int get _fontIndex => ReadingFont.level.value; // shared, remembered
  final _strip = ScrollController();

  // My data for this chapter (user_data.db).
  Set<int> _highlighted = {};
  Set<int> _bookmarked = {};
  Set<int> _readChapters = {};
  bool get _done => _readChapters.contains(widget.chapter);
  int? _flash; // verse briefly marked after jumping to it
  final _verseKeys = <int, GlobalKey>{};
  final _textScroll = ScrollController();

  Future<void> _loadMine() async {
    try {
      final b = widget.bookId, c = widget.chapter;
      final h = await ReadingDb.highlightedVerses(b, c);
      final m = await ReadingDb.bookmarkedVerses(b, c);
      final r = await ReadingDb.readChapters(b);
      if (!mounted) return;
      setState(() {
        _highlighted = h;
        _bookmarked = m;
        _readChapters = r;
      });
    } catch (_) {}
  }

  void _savePosition(int verse) {
    if (!BibleDb.hasText(widget.bookId)) return;
    ReadingDb.setPosition(
      widget.bookId,
      widget.chapter,
      verse,
    ).catchError((_) {});
  }

  void _scrollTo(int verse) {
    final ctx = _verseKeys[verse]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
    setState(() => _flash = verse);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  /// First verse visible at the top of the text — saved as "وقفت هنا".
  int? _topVisibleVerse() {
    final viewport = _textScroll.position.context.storageContext
        .findRenderObject();
    if (viewport is! RenderBox) return null;
    final top = viewport.localToGlobal(Offset.zero).dy + 8;
    for (final v in _verses ?? const <BibleVerse>[]) {
      final box = _verseKeys[v.verse]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top) return v.verse;
    }
    return null;
  }

  Future<void> _setDone(bool done) async {
    final b = widget.bookId, c = widget.chapter;
    await ReadingDb.setChapterRead(b, c, done);
    // Finished → "وقفت هنا" moves to the start of the next chapter.
    final next = _next;
    if (done && next != null) await ReadingDb.setPosition(b, next, 1);
    await _loadMine();
    if (!mounted) return;
    qToast(
      context,
      done
          ? 'برافو! خلصت الأصحاح ${arabicOrdinal(c)}'
          : 'شيلنا علامة إنك خلصته',
    );
  }

  // Chapter recording (moved from the old app). Plays the rest of the book
  // in the background; this screen follows along to the next chapter.
  final _audio = ChapterPlayer.instance;
  AudioPlayer get _player => _audio.player;
  final _subs = <StreamSubscription<Object?>>[];
  bool _audioLoading = false;
  bool _wasCurrent = false;
  bool get _audioHere => _audio.isCurrent(widget.bookId, widget.chapter);
  bool get _playing => _audioHere && _player.playing;

  BibleBook? get _book => bibleBookById(widget.bookId);
  int get _total {
    final c = _book?.chapters ?? 0;
    return c > 0 ? c : (widget.chapter + 3 < 8 ? 8 : widget.chapter + 3);
  }

  /// The book's chapter numbers in order: 1…n, or e.g. 10–16 for تتمة أستير.
  List<int> get _list {
    final b = _book;
    if (b != null && b.chapters > 0) return b.chapterList;
    return [for (var i = 1; i <= _total; i++) i];
  }

  int? get _prev {
    final i = _list.indexOf(widget.chapter);
    return i > 0 ? _list[i - 1] : null;
  }

  int? get _next {
    final l = _list, i = l.indexOf(widget.chapter);
    return i >= 0 && i < l.length - 1 ? l[i + 1] : null;
  }

  String get _shortName =>
      _book?.shortName ?? widget.bookName.replaceFirst('إنجيل ', '');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_strip.hasClients) return;
      final target = (_list.indexOf(widget.chapter) - 2) * 48.0;
      _strip.jumpTo(target.clamp(0.0, _strip.position.maxScrollExtent));
    });
    _loadText();
    _loadMine();
    _savePosition(widget.initialVerse ?? 1);
    _wasCurrent = _audioHere;
    _subs
      ..add(_player.playingStream.listen((_) => _refresh()))
      ..add(_player.currentIndexStream.listen((_) => _onChapterChanged()));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// The player moved on to another chapter of this book: open it, so the
  /// text on screen matches what is being read.
  void _onChapterChanged() {
    if (!mounted) return;
    final c = _audio.chapter;
    if (_wasCurrent &&
        _audio.bookId == widget.bookId &&
        c != null &&
        c != widget.chapter &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      _wasCurrent = false;
      _go(c);
      return;
    }
    _wasCurrent = _audioHere;
    _refresh();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    for (final r in _wordTaps.values) {
      r.dispose();
    }
    _strip.dispose();
    _textScroll.dispose();
    super.dispose();
  }

  void _go(int chapter) {
    if (!_list.contains(chapter) || chapter == widget.chapter) return;
    Navigator.of(context).pushReplacementNamed(
      Routes.chapter,
      arguments: {
        'bookId': widget.bookId,
        'bookName': widget.bookName,
        'chapter': chapter,
      },
    );
  }

  Future<void> _toggleAudio() async {
    if (_audioLoading) return;
    if (_audioHere) {
      _player.playing ? await _player.pause() : unawaited(_player.play());
      return;
    }
    if (!BibleAudio.has(widget.bookId)) {
      qToast(context, 'مفيش تسجيل صوتي للسفر ده');
      return;
    }
    setState(() => _audioLoading = true);
    try {
      await _audio.playBook(
        bookId: widget.bookId,
        bookName: widget.bookName,
        chapter: widget.chapter,
        lastChapter: _total < widget.chapter ? widget.chapter : _total,
      );
      _wasCurrent = true;
    } catch (_) {
      if (mounted) qToast(context, 'مش قادر أشغّل التسجيل، اتأكد من النت');
    } finally {
      if (mounted) setState(() => _audioLoading = false);
    }
  }

  String get _ref =>
      '$_shortName ${arDigits(widget.chapter)} : ${arDigits(_selected ?? 1)}';

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return QPage(
      child: Stack(
        children: [
          Column(
            children: [
              QHeader(
                title: widget.bookName,
                subtitle: (_verses?.isNotEmpty ?? false)
                    ? 'الأصحاح ${arabicOrdinal(widget.chapter)} · ${arDigits(_verses!.length)} آية'
                    : 'الأصحاح ${arabicOrdinal(widget.chapter)}',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (BibleDb.hasText(widget.bookId)) ...[
                      Semantics(
                        button: true,
                        label: _done ? 'خلصت الأصحاح ده' : 'علّم إنك خلصته',
                        child: QTap(
                          radius: 14,
                          onTap: () => _setDone(!_done),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _done ? QC.green : QC.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: _done
                                  ? null
                                  : Border.all(color: QC.border),
                            ),
                            alignment: Alignment.center,
                            child: QIcon(
                              _check,
                              size: 20,
                              color: _done ? QC.white : QC.green,
                              stroke: 2.6,
                            ),
                          ),
                        ),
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
              _chapterStrip(),
              Expanded(
                child: NotificationListener<ScrollEndNotification>(
                  onNotification: (_) {
                    final v = _topVisibleVerse();
                    if (v != null) _savePosition(v);
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: _textScroll,
                    padding: EdgeInsets.fromLTRB(
                      8,
                      4,
                      8,
                      84 + bottomInset + (_selected != null ? 90 : 16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
                          child: Column(
                            children: [
                              const QCross(size: 26),
                              const SizedBox(height: 6),
                              Text(
                                'الأصحاح ${arabicOrdinal(widget.chapter)}',
                                style: QT.kufi(
                                  20,
                                  w: FontWeight.w800,
                                  c: QC.brown,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const SizedBox(
                                width: 200,
                                child: QPatternBar(opacity: 0.45),
                              ),
                            ],
                          ),
                        ),
                        ..._body(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_selected != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 100 + bottomInset,
              child: _toolbar(),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _bottomBar(bottomInset),
          ),
        ],
      ),
    );
  }

  List<Widget> _body() {
    Widget note(String text, {VoidCallback? retry}) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 0),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: QT.plex(15, w: FontWeight.w600, c: QC.muted),
          ),
          if (retry != null) ...[
            const SizedBox(height: 14),
            QButton.outline(label: 'حاول تاني', onTap: retry, height: 44),
          ],
        ],
      ),
    );
    if (!BibleDb.hasText(widget.bookId)) {
      return [note('نص السفر ده لسه مش متاح في التطبيق')];
    }
    if (_loadFailed) {
      return [note('مقدرناش نفتح نص الأصحاح', retry: _loadText)];
    }
    final verses = _verses;
    if (verses == null) {
      // Verses-shaped placeholder while the text loads.
      return [
        QSkeleton.text(
          title: false,
          paragraphs: 5,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        ),
      ];
    }
    if (verses.isEmpty) return [note('الأصحاح ده مش موجود')];
    return [
      for (var i = 0; i < verses.length; i++) ...[
        if (verses[i].heading != null)
          Padding(
            padding: EdgeInsets.fromLTRB(12, i == 0 ? 0 : 18, 12, 8),
            child: Text(
              verses[i].heading!,
              style: QT.kufi(15, w: FontWeight.w700, c: QC.brown),
            ),
          )
        else if (i > 0)
          const SizedBox(height: 4),
        // Own layer per verse: scrolling moves the painted verses instead
        // of repainting the whole chapter's text (with its thickening
        // shadows) every frame; a tap repaints only that verse.
        RepaintBoundary(child: _verse(verses[i].verse, verses[i].text)),
      ],
      const SizedBox(height: 28),
      _doneCard(),
    ];
  }

  /// End of the chapter: "خلصت الأصحاح" (or its state + next chapter).
  Widget _doneCard() {
    final next = _next;
    final hasNext = next != null;
    if (!_done) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: QCard(
          color: QC.greenPale,
          borderColor: QC.greenBorder,
          child: Column(
            children: [
              Text(
                'خلصت قراية الأصحاح؟',
                style: QT.kufi(16, w: FontWeight.w800, c: QC.greenDark),
              ),
              const SizedBox(height: 4),
              Text(
                'علّمه علشان نتابع معاك اللي قريته',
                style: QT.plex(13, c: QC.greenText),
              ),
              const SizedBox(height: 12),
              QButton(
                label: 'خلصت الأصحاح',
                leadingIcon: _check,
                bg: QC.green,
                height: 48,
                onTap: () => _setDone(true),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: QCard(
        color: QC.greenPale,
        borderColor: QC.greenBorder,
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: QC.green,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const QIcon(_check, size: 22, color: QC.white, stroke: 3),
            ),
            const SizedBox(height: 8),
            Text(
              'خلصت الأصحاح ${arabicOrdinal(widget.chapter)}',
              style: QT.kufi(16, w: FontWeight.w800, c: QC.greenDark),
            ),
            const SizedBox(height: 12),
            if (hasNext)
              QButton(
                label: 'الأصحاح ${arabicOrdinal(next)}',
                bg: QC.green,
                height: 48,
                onTap: () => _go(next),
              ),
            TextButton(
              onPressed: () => _setDone(false),
              child: Text(
                'لسه ما خلصتوش',
                style: QT.plex(13, w: FontWeight.w600, c: QC.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chapterStrip() => SizedBox(
    height: 56,
    child: ListView.separated(
      controller: _strip,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
      itemCount: _list.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final n = _list[i];
        final active = n == widget.chapter;
        final read = _readChapters.contains(n);
        return QTap(
          radius: 12,
          onTap: () => _go(n),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active
                  ? QC.green
                  : read
                  ? QC.greenSoft
                  : QC.surface,
              borderRadius: BorderRadius.circular(12),
              border: active || read ? null : Border.all(color: QC.border),
            ),
            alignment: Alignment.center,
            child: Text(
              arDigits(n),
              style: QT.kufi(
                15,
                c: active
                    ? QC.white
                    : read
                    ? QC.greenDark
                    : QC.text,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _verse(int n, String text) {
    final selected = _selected == n;
    final highlighted = _highlighted.contains(n);
    final saved = _bookmarked.contains(n);
    final content = AnimatedContainer(
      key: _verseKeys.putIfAbsent(n, GlobalKey.new),
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: selected ? 10 : 4,
      ),
      decoration: BoxDecoration(
        color: selected || _flash == n
            ? QC.tan
            : highlighted
            ? QC.peach
            : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 6),
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: selected ? QC.surface : _badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  arDigits(n),
                  style: QT.plex(12, w: FontWeight.w700, c: QC.amber),
                ),
              ),
              if (saved)
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: QIcon(
                    _bookmarkIcon,
                    size: 14,
                    color: QC.gold,
                    stroke: 2.2,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            // Same text style as the Agpeya and prayers (see QT.reading).
            child: _verseText(n, text),
          ),
        ],
      ),
    );
    return GestureDetector(
      onTap: () => setState(() => _selected = selected ? null : n),
      behavior: HitTestBehavior.opaque,
      child: !selected
          ? content
          : ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  content,
                  // inset 3px gold edge on the start (right) side, as in the design
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    bottom: 0,
                    child: SizedBox(
                      width: 3,
                      child: ColoredBox(color: QC.gold),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// The verse text; words with a meaning are green with a dotted
  /// underline, and a tap on one opens its meaning (not the verse toolbar).
  Widget _verseText(int n, String text) {
    final size = _fontSizes[_fontIndex];
    final style = QT.reading(size);
    final words = _words[n] ?? const <WordSpan>[];
    if (words.isEmpty) return Text(text, style: style);
    final wordStyle = QT
        .reading(size, c: QC.green)
        .copyWith(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
          decorationColor: QC.green.withValues(alpha: 0.7),
        );
    var at = 0;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (final w in words) ...[
            if (w.start > at) TextSpan(text: text.substring(at, w.start)),
            TextSpan(
              text: text.substring(w.start, at = w.end),
              style: wordStyle,
              recognizer:
                  _wordTaps.putIfAbsent(
                      '$n:${w.start}',
                      () => TapGestureRecognizer(),
                    )
                    ..onTap = () => showWordSheet(
                      context,
                      w.word,
                      bookId: widget.bookId,
                      chapter: widget.chapter,
                      verse: n,
                      reference:
                          '$_shortName ${arDigits(widget.chapter)} : ${arDigits(n)}',
                    ),
            ),
          ],
          if (at < text.length) TextSpan(text: text.substring(at)),
        ],
      ),
    );
  }

  Widget _toolbar() {
    Widget iconBtn(String label, Widget child, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      child: QTap(
        radius: 12,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 40,
          decoration: BoxDecoration(
            color: QC.surface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
    final n = _selected!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: QC.text,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: QC.text.withValues(alpha: 0.25),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _ref,
              overflow: TextOverflow.ellipsis,
              style: QT.plex(
                12,
                w: FontWeight.w600,
                c: QC.adapt(const Color(0xFFF6E6D8)),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'تفسير الآية',
            child: QTap(
              radius: 12,
              // Commentary.dc.html: a sheet over the chapter, not a new page.
              onTap: () {
                final ref = _ref, text = _textOf(n) ?? '';
                setState(() => _selected = null); // no toolbar under the sheet
                showCommentarySheet(
                  context,
                  bookId: widget.bookId,
                  chapter: widget.chapter,
                  verse: n,
                  verseText: text,
                  reference: ref,
                );
              },
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: QC.green,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const QIcon(QI.bulb, size: 18, color: QC.white),
                    const SizedBox(width: 4),
                    Text(
                      'تفسير',
                      style: QT.plex(13, w: FontWeight.w700, c: QC.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          iconBtn(
            'تمييز',
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: QC.gold, shape: BoxShape.circle),
            ),
            () {
              final on = !_highlighted.contains(n);
              setState(() {
                on ? _highlighted.add(n) : _highlighted.remove(n);
                _selected = null;
              });
              ReadingDb.setHighlight(
                widget.bookId,
                widget.chapter,
                n,
                on,
              ).catchError((_) {});
            },
          ),
          const SizedBox(width: 4),
          iconBtn(
            _bookmarked.contains(n) ? 'شيل من المحفوظات' : 'حفظ',
            QIcon(
              _bookmarkIcon,
              size: 20,
              color: _bookmarked.contains(n) ? QC.gold : QC.white,
              stroke: 2,
            ),
            () async {
              try {
                final on = await ReadingDb.toggleBookmark(
                  widget.bookId,
                  widget.chapter,
                  n,
                  _textOf(n) ?? '',
                );
                if (!mounted) return;
                setState(() {
                  on ? _bookmarked.add(n) : _bookmarked.remove(n);
                });
                qToast(
                  context,
                  on ? 'اتحفظت في آياتك المحفوظة' : 'اتشالت من المحفوظات',
                );
              } catch (_) {
                if (mounted) qToast(context, 'معرفناش نحفظ الآية');
              }
            },
          ),
          const SizedBox(width: 4),
          iconBtn('نسخ', const QIcon(QI.copy, size: 20, color: QC.white), () {
            Clipboard.setData(
              ClipboardData(text: '${_textOf(n) ?? ''}\n($_ref)'),
            );
            qToast(context, 'اتنسخت الآية');
          }),
          const SizedBox(width: 4),
          iconBtn(
            'مشاركة',
            const QIcon(QI.share, size: 20, color: QC.white),
            () => Navigator.of(context).pushNamed(
              Routes.verseShare,
              arguments: {'verse': _textOf(n) ?? '', 'reference': _ref},
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(double bottomInset) {
    final prev = _prev, next = _next;
    final hasPrev = prev != null;
    final hasNext = next != null;
    Widget link(String label, bool enabled, bool prev, VoidCallback onTap) {
      final c = enabled ? QC.brown : QC.brown.withValues(alpha: 0.35);
      return QTap(
        radius: 12,
        onTap: enabled ? onTap : null,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (prev) ...[
                QIcon(QI.back, size: 18, color: c, stroke: 2.2),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: QT.plex(13, w: FontWeight.w700, c: c),
              ),
              if (!prev) ...[
                const SizedBox(width: 6),
                QIcon(QI.chevron, size: 18, color: c, stroke: 2.2),
              ],
            ],
          ),
        ),
      );
    }

    final bar = Container(
      height: 84 + bottomInset,
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + bottomInset),
      decoration: BoxDecoration(
        color: QC.surface,
        border: Border(top: BorderSide(color: QC.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          link(
            'الأصحاح ${arDigits(prev ?? _list.first)}',
            hasPrev,
            true,
            () => _go(prev ?? widget.chapter),
          ),
          Semantics(
            button: true,
            label: 'استماع للأصحاح',
            child: GestureDetector(
              onTap: _toggleAudio,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: QC.green,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: QC.green.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: _audioLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: QC.white,
                        ),
                      )
                    : _playing
                    ? const QIcon(
                        '<path d="M8 5v14M16 5v14"/>',
                        size: 22,
                        color: QC.white,
                        stroke: 3,
                      )
                    : const QIcon(
                        '<path d="M8 5l11 7-11 7z" fill="currentColor" stroke="none"/>',
                        size: 22,
                        color: QC.white,
                      ),
              ),
            ),
          ),
          link(
            'الأصحاح ${arDigits(next ?? _list.last)}',
            hasNext,
            false,
            () => _go(next ?? widget.chapter),
          ),
        ],
      ),
    );
    if (!_audioHere) return bar;
    return Stack(
      children: [
        bar,
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (_, snap) {
              final total = _player.duration?.inMilliseconds ?? 0;
              final pos = snap.data?.inMilliseconds ?? 0;
              return LinearProgressIndicator(
                value: total > 0 ? (pos / total).clamp(0.0, 1.0) : null,
                minHeight: 3,
                backgroundColor: Colors.transparent,
                color: QC.green,
              );
            },
          ),
        ),
      ],
    );
  }
}
