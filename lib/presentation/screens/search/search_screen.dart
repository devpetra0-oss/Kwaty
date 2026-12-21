import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/services/bible_db.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../bible/bible_books_screen.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

/// Search.dc.html — البحث في الكتاب (بالموضوع / بكلمة / بشاهد)
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _searchIcon =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>';
  static const _x = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const _bookmark = '<path d="M6 3h12v18l-6-4-6 4z"/>';
  static const _tabs = ['بالموضوع', 'بكلمة', 'بشاهد'];
  static const _topics = [
    'السلام',
    'الخوف',
    'الرجاء',
    'الصبر',
    'الغفران',
    'المحبة',
    'الإيمان',
  ];
  // Roots used to highlight matches for each topic chip.
  static const _roots = {
    'السلام': ['سلام'],
    'الخوف': ['خوف', 'تخف'],
    'الرجاء': ['رجاء'],
    'الصبر': ['صبر'],
    'الغفران': ['غفر'],
    'المحبة': ['محب', 'أحب'],
    'الإيمان': ['إيمان'],
  };

  static const _limit = 200;
  static const _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  String _ar(int n) =>
      n.toString().split('').map((d) => _arDigits[int.parse(d)]).join();

  final _ctrl = TextEditingController(text: 'السلام');
  int _tab = 0;
  // Saved verses as "book:chapter:verse" (user_data.db).
  Set<String> _saved = {};
  static String _key(BibleVerse v) => '${v.book}:${v.chapter}:${v.verse}';

  Future<void> _loadSaved() async {
    try {
      final b = await ReadingDb.bookmarks();
      if (mounted) {
        setState(
          () =>
              _saved = {for (final x in b) '${x.book}:${x.chapter}:${x.verse}'},
        );
      }
    } catch (_) {}
  }

  Future<void> _toggleSaved(BibleVerse v) async {
    try {
      final on = await ReadingDb.toggleBookmark(
        v.book,
        v.chapter,
        v.verse,
        v.text,
      );
      if (!mounted) return;
      setState(() => on ? _saved.add(_key(v)) : _saved.remove(_key(v)));
      qToast(context, on ? 'اتحفظت في آياتك' : 'اتشالت من المحفوظات');
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نحفظ الآية');
    }
  }

  List<BibleVerse> _results = const [];
  bool _loading = false;
  bool _failed = false;
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _run();
    _loadSaved();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  String get _q => _ctrl.text.trim();

  /// Normalised word parts used for the query and the highlight.
  List<String> get _stems {
    final q = _q;
    if (q.isEmpty || _tab == 2) return const [];
    if (_roots.containsKey(q)) {
      return _roots[q]!.map(BibleDb.normalize).toList();
    }
    return BibleDb.normalize(q)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w.startsWith('ال') && w.length > 3 ? w.substring(2) : w)
        .toList();
  }

  void _changed() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _run);
  }

  void _setQuery(String q) {
    _ctrl.text = q;
    _debounce?.cancel();
    _run();
  }

  Future<void> _run() async {
    final q = _q;
    final id = ++_seq;
    if (q.isEmpty) {
      setState(() {
        _results = const [];
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      List<BibleVerse> r;
      if (_tab == 2) {
        r = await _byReference(q);
      } else if (_roots.containsKey(q)) {
        // Topic chip: verses containing any of its roots.
        final seen = <String>{};
        r = [];
        for (final root in _roots[q]!) {
          for (final v in await BibleDb.search(root, limit: _limit)) {
            if (seen.add('${v.book}:${v.chapter}:${v.verse}')) r.add(v);
          }
        }
        r.sort(
          (a, b) => a.book != b.book
              ? a.book - b.book
              : a.chapter != b.chapter
              ? a.chapter - b.chapter
              : a.verse - b.verse,
        );
        if (r.length > _limit) r = r.sublist(0, _limit);
      } else {
        r = await BibleDb.search(_stems.join(' '), limit: _limit);
      }
      if (id == _seq && mounted) {
        setState(() {
          _results = r;
          _loading = false;
        });
      }
    } catch (_) {
      if (id == _seq && mounted) {
        setState(() {
          _results = const [];
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// "يوحنا ١٤" → the whole chapter, "يوحنا ١٤ : ٢٧" (or 14:27) → that verse.
  Future<List<BibleVerse>> _byReference(String q) async {
    var t = q;
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(_arDigits[i], '$i');
    }
    final m = RegExp(
      r'^(.*?)\s*(\d+)\s*(?:[:.,،\s]\s*(\d+))?\s*$',
    ).firstMatch(t);
    if (m == null) return const [];
    final book = findBibleBook(m.group(1)!);
    if (book == null) return const [];
    final chapter = int.parse(m.group(2)!);
    final verse = m.group(3) == null ? null : int.parse(m.group(3)!);
    if (verse != null) {
      final v = await BibleDb.verse(book.id, chapter, verse);
      return v == null ? const [] : [v];
    }
    return BibleDb.chapter(book.id, chapter);
  }

  String _refOf(BibleVerse v) =>
      '${bibleBookById(v.book)?.shortName ?? ''} ${_ar(v.chapter)} : ${_ar(v.verse)}';

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'البحث في الكتاب'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                _searchField(),
                const SizedBox(height: 14),
                _tabBar(),
                if (_tab == 0) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final t in _topics) _chip(t)],
                  ),
                ],
                if (_q.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _tab == 2 ? 'نتائج «$_q»' : 'آيات عن «$_q»',
                          style: QT.kufi(16),
                        ),
                      ),
                      Text(
                        _loading
                            ? '…'
                            : results.length >= _limit
                            ? '+${_ar(_limit)} نتيجة'
                            : '${_ar(results.length)} نتائج',
                        style: QT.plex(13, c: QC.muted),
                      ),
                    ],
                  ),
                  for (final v in results) ...[
                    const SizedBox(height: 14),
                    _result(v),
                  ],
                  if (_loading && results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: QSkeleton.list(
                        count: 4,
                        height: 96,
                        leading: false,
                        padding: EdgeInsets.zero,
                      ),
                    )
                  else if (results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Center(
                        child: Text(
                          _failed
                              ? 'مقدرناش نبحث دلوقتي، جرّب تاني'
                              : _tab == 2
                              ? 'اكتب اسم السفر ورقم الأصحاح، مثلًا: يوحنا ١٤ : ٢٧'
                              : 'مفيش نتائج، جرّب كلمة تانية',
                          textAlign: TextAlign.center,
                          style: QT.plex(14, c: QC.muted),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() => Container(
    height: 52,
    padding: const EdgeInsetsDirectional.only(start: 16, end: 12),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.brown, width: 1.5),
    ),
    child: Row(
      children: [
        QIcon.raw(_searchIcon, size: 20, color: QC.brown),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _ctrl,
            onChanged: (_) => _changed(),
            onSubmitted: (_) {
              _debounce?.cancel();
              _run();
            },
            textInputAction: TextInputAction.search,
            style: QT.plex(16, w: FontWeight.w600),
            cursorColor: QC.brown,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: _tab == 2 ? 'مثال: يوحنا ١٤' : 'اكتب كلمة أو موضوع',
              hintStyle: QT.plex(16, c: QC.faint),
            ),
          ),
        ),
        if (_q.isNotEmpty) ...[
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'مسح',
            child: GestureDetector(
              onTap: () => _setQuery(''),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: QC.tan,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: QIcon.raw(_x, size: 14, color: QC.muted, stroke: 2.2),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _tabBar() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: QC.adapt(const Color(0xFFEFE5D6)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        for (var i = 0; i < _tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (i == _tab) return;
                setState(() => _tab = i);
                _run();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 38,
                decoration: BoxDecoration(
                  color: i == _tab ? QC.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: i == _tab
                      ? const [
                          BoxShadow(
                            color: Color(0x142B1712),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  _tabs[i],
                  style: QT.plex(
                    13,
                    w: FontWeight.w700,
                    c: i == _tab ? QC.brown : QC.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _chip(String t) {
    final on = _q == t;
    return GestureDetector(
      onTap: () => _setQuery(t),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(999),
          border: on ? null : Border.all(color: QC.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t,
              style: QT.plex(
                13,
                w: FontWeight.w600,
                c: on ? QC.white : QC.text,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Splits verse text into words, wrapping words containing a stem in a "mark".
  List<InlineSpan> _highlight(String text) {
    final stems = _stems;
    final base = QT.amiri(18, h: 1.85);
    final parts = text.split(' ');
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      final w = parts[i];
      final plainW = BibleDb.normalize(w);
      final hit = stems.isNotEmpty && stems.any(plainW.contains);
      if (hit) {
        // Keep trailing punctuation outside the mark, like the design.
        final m = RegExp(r'^(.*?)([،.:؛!؟]*)$').firstMatch(w)!;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: QC.peach,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                m.group(1)!,
                style: base.copyWith(color: QC.brown, height: 1.3),
              ),
            ),
          ),
        );
        spans.add(TextSpan(text: m.group(2)!, style: base));
      } else {
        spans.add(TextSpan(text: w, style: base));
      }
      if (i < parts.length - 1) spans.add(TextSpan(text: ' ', style: base));
    }
    return spans;
  }

  Widget _btn(
    String icon,
    String label,
    VoidCallback onTap, {
    bool filled = false,
  }) => Semantics(
    button: true,
    label: label,
    child: QTap(
      onTap: onTap,
      radius: 12,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: filled ? QC.tan : QC.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: QIcon.raw(icon, size: 18, color: QC.brown),
      ),
    ),
  );

  Widget _result(BibleVerse v) {
    final ref = _refOf(v);
    final saved = _saved.contains(_key(v));
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: QC.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(TextSpan(children: _highlight(v.text))),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushNamed(
                      Routes.chapter,
                      arguments: {
                        'bookId': v.book,
                        'bookName': bibleBookById(v.book)?.fullName ?? '',
                        'chapter': v.chapter,
                      },
                    ),
                    child: Text(
                      ref,
                      style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
                    ),
                  ),
                ),
              ),
              _btn(_bookmark, 'حفظ', () => _toggleSaved(v), filled: saved),
              const SizedBox(width: 6),
              _btn(
                QI.share,
                'مشاركة',
                () => Navigator.of(context).pushNamed(
                  Routes.verseShare,
                  arguments: {'verse': v.text, 'reference': ref},
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
