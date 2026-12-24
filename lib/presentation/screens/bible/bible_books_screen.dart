// OT.dc.html / NT.dc.html — قائمة أسفار العهد القديم والجديد.
import 'package:flutter/material.dart';
import '../../../data/services/bible_db.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../../design/route_ready.dart';

// ─────────────────────────── Shared Bible helpers ───────────────────────────
String arDigits(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}

/// "الخامس", "الثاني عشر" … falls back to Arabic digits past 20.
String arabicOrdinal(int n) {
  const o = [
    '',
    'الأول',
    'الثاني',
    'الثالث',
    'الرابع',
    'الخامس',
    'السادس',
    'السابع',
    'الثامن',
    'التاسع',
    'العاشر',
    'الحادي عشر',
    'الثاني عشر',
    'الثالث عشر',
    'الرابع عشر',
    'الخامس عشر',
    'السادس عشر',
    'السابع عشر',
    'الثامن عشر',
    'التاسع عشر',
    'العشرون',
  ];
  return (n > 0 && n < o.length) ? o[n] : arDigits(n);
}

/// "٥٠ أصحاحًا", "٤ أصحاحات", "أصحاح واحد", "أصحاحان".
String chaptersPhrase(int n, {bool psalms = false}) {
  if (psalms) return '${arDigits(n)} مزمورًا';
  if (n == 1) return 'أصحاح واحد';
  if (n == 2) return 'أصحاحان';
  if (n >= 3 && n <= 10) return '${arDigits(n)} أصحاحات';
  return '${arDigits(n)} أصحاحًا';
}

class BibleBook {
  final int id; // OT 1–48, NT 49–75
  final int number; // order inside its testament (shown in the circle)
  final String name; // as in the list
  final int chapters; // 0 = additions only
  final String? note; // custom subtitle (e.g. "إضافات للسفر")
  /// Chapter numbers when they don't run 1…[chapters]: the additions to
  /// Esther (10–16) and Daniel (3, 13, 14) keep the full book's numbering.
  final List<int>? numbers;
  const BibleBook(
    this.id,
    this.number,
    this.name,
    this.chapters, [
    this.note,
    this.numbers,
  ]);

  List<int> get chapterList =>
      numbers ?? [for (var i = 1; i <= chapters; i++) i];

  bool get isNew => id > 48;
  bool get isPsalms => name == 'المزامير';
  String get subtitle => note ?? chaptersPhrase(chapters, psalms: isPsalms);

  /// Title used on the chapters/reading screens ("إنجيل متى").
  String get fullName => (isNew && number <= 4) ? 'إنجيل $name' : name;

  /// Short name used in references ("متى ٥ : ٦").
  String get shortName => name;
}

class BookGroup {
  final String chip;
  final String title;
  final String count;
  final List<BibleBook> books;
  const BookGroup(this.chip, this.title, this.count, this.books);
}

const otGroups = [
  BookGroup('الشريعة', 'الشريعة (أسفار موسى)', '٥ أسفار', [
    BibleBook(1, 1, 'التكوين', 50),
    BibleBook(2, 2, 'الخروج', 40),
    BibleBook(3, 3, 'اللاويين', 27),
    BibleBook(4, 4, 'العدد', 36),
    BibleBook(5, 5, 'التثنية', 34),
  ]),
  BookGroup('التاريخية', 'الأسفار التاريخية', '١٢ سفرًا', [
    BibleBook(6, 6, 'يشوع', 24),
    BibleBook(7, 7, 'القضاة', 21),
    BibleBook(8, 8, 'راعوث', 4),
    BibleBook(9, 9, 'صموئيل الأول', 31),
    BibleBook(10, 10, 'صموئيل الثاني', 24),
    BibleBook(11, 11, 'الملوك الأول', 22),
    BibleBook(12, 12, 'الملوك الثاني', 25),
    BibleBook(13, 13, 'أخبار الأيام الأول', 29),
    BibleBook(14, 14, 'أخبار الأيام الثاني', 36),
    BibleBook(15, 15, 'عزرا', 10),
    BibleBook(16, 16, 'نحميا', 13),
    BibleBook(17, 17, 'أستير', 10),
  ]),
  BookGroup('الحكمة', 'أسفار الحكمة والشعر', '٥ أسفار', [
    BibleBook(18, 18, 'أيوب', 42),
    BibleBook(19, 19, 'المزامير', 150),
    BibleBook(20, 20, 'الأمثال', 31),
    BibleBook(21, 21, 'الجامعة', 12),
    BibleBook(22, 22, 'نشيد الأنشاد', 8),
  ]),
  BookGroup('الأنبياء الكبار', 'الأنبياء الكبار', '٥ أسفار', [
    BibleBook(23, 23, 'إشعياء', 66),
    BibleBook(24, 24, 'إرميا', 52),
    BibleBook(25, 25, 'مراثي إرميا', 5),
    BibleBook(26, 26, 'حزقيال', 48),
    BibleBook(27, 27, 'دانيال', 12),
  ]),
  BookGroup('الأنبياء الصغار', 'الأنبياء الصغار', '١٢ سفرًا', [
    BibleBook(28, 28, 'هوشع', 14),
    BibleBook(29, 29, 'يوئيل', 3),
    BibleBook(30, 30, 'عاموس', 9),
    BibleBook(31, 31, 'عوبديا', 1),
    BibleBook(32, 32, 'يونان', 4),
    BibleBook(33, 33, 'ميخا', 7),
    BibleBook(34, 34, 'ناحوم', 3),
    BibleBook(35, 35, 'حبقوق', 3),
    BibleBook(36, 36, 'صفنيا', 3),
    BibleBook(37, 37, 'حجي', 2),
    BibleBook(38, 38, 'زكريا', 14),
    BibleBook(39, 39, 'ملاخي', 4),
  ]),
  BookGroup('القانونية الثانية', 'الأسفار القانونية الثانية', '٩ أسفار', [
    BibleBook(40, 40, 'طوبيا', 14),
    BibleBook(41, 41, 'يهوديت', 16),
    BibleBook(42, 42, 'تتمة أستير', 7, 'إضافات للسفر · ص ١٠–١٦', [
      10,
      11,
      12,
      13,
      14,
      15,
      16,
    ]),
    BibleBook(43, 43, 'الحكمة', 19),
    BibleBook(44, 44, 'يشوع بن سيراخ', 51),
    BibleBook(45, 45, 'باروخ', 6),
    BibleBook(46, 46, 'تتمة دانيال', 3, 'إضافات للسفر · ص ٣، ١٣، ١٤', [
      3,
      13,
      14,
    ]),
    BibleBook(47, 47, 'المكابيين الأول', 16),
    BibleBook(48, 48, 'المكابيين الثاني', 15),
  ]),
];

const ntGroups = [
  BookGroup('الأناجيل', 'الأناجيل', '٤ أسفار', [
    BibleBook(49, 1, 'متى', 28),
    BibleBook(50, 2, 'مرقس', 16),
    BibleBook(51, 3, 'لوقا', 24),
    BibleBook(52, 4, 'يوحنا', 21),
  ]),
  BookGroup('أعمال الرسل', 'السفر التاريخي', 'سفر واحد', [
    BibleBook(53, 5, 'أعمال الرسل', 28),
  ]),
  BookGroup('رسائل بولس', 'رسائل بولس الرسول', '١٤ سفرًا', [
    BibleBook(54, 6, 'رومية', 16),
    BibleBook(55, 7, 'كورنثوس الأولى', 16),
    BibleBook(56, 8, 'كورنثوس الثانية', 13),
    BibleBook(57, 9, 'غلاطية', 6),
    BibleBook(58, 10, 'أفسس', 6),
    BibleBook(59, 11, 'فيلبي', 4),
    BibleBook(60, 12, 'كولوسي', 4),
    BibleBook(61, 13, 'تسالونيكي الأولى', 5),
    BibleBook(62, 14, 'تسالونيكي الثانية', 3),
    BibleBook(63, 15, 'تيموثاوس الأولى', 6),
    BibleBook(64, 16, 'تيموثاوس الثانية', 4),
    BibleBook(65, 17, 'تيطس', 3),
    BibleBook(66, 18, 'فليمون', 1),
    BibleBook(67, 19, 'العبرانيين', 13),
  ]),
  BookGroup('الرسائل الجامعة', 'الرسائل الجامعة', '٧ أسفار', [
    BibleBook(68, 20, 'يعقوب', 5),
    BibleBook(69, 21, 'بطرس الأولى', 5),
    BibleBook(70, 22, 'بطرس الثانية', 3),
    BibleBook(71, 23, 'يوحنا الأولى', 5),
    BibleBook(72, 24, 'يوحنا الثانية', 1),
    BibleBook(73, 25, 'يوحنا الثالثة', 1),
    BibleBook(74, 26, 'يهوذا', 1),
  ]),
  BookGroup('الرؤيا', 'سفر النبوة', 'سفر واحد', [
    BibleBook(75, 27, 'الرؤيا', 22),
  ]),
];

BibleBook? bibleBookById(int id) {
  for (final g in [...otGroups, ...ntGroups]) {
    for (final b in g.books) {
      if (b.id == id) return b;
    }
  }
  return null;
}

/// "المزامير" and "مزامير" compare equal.
String _bookKey(String s) {
  final n = BibleDb.normalize(s);
  return n.startsWith("ال") ? n.substring(2) : n;
}

/// Book with text from a typed name: "يوحنا", "إنجيل متى", "١ كورنثوس",
/// "كورنثوس الأولى", or a prefix like "تسالو". Ignores diacritics.
BibleBook? findBibleBook(String raw) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var n = raw;
  for (var i = 0; i < 10; i++) {
    n = n.replaceAll(digits[i], '$i');
  }
  n = BibleDb.normalize(
    n,
  ).replaceFirst(RegExp(r'^(انجيل|سفر|رساله)\s+'), '').trim();
  if (n.isEmpty) return null;
  // Common ways people write some book names (normalised forms).
  const aliases = {
    'مزمور': 'المزامير',
    'مز': 'المزامير',
    'متي': 'متى',
    'مت': 'متى',
    'مر': 'مرقس',
    'لو': 'لوقا',
    'يو': 'يوحنا',
    'اعمال': 'أعمال الرسل',
    'اع': 'أعمال الرسل',
    'رو': 'رومية',
    'رويا': 'الرؤيا',
    'روءيا': 'الرؤيا',
    'رؤيا': 'الرؤيا',
    'رؤيا يوحنا': 'الرؤيا',
    'امثال': 'الأمثال',
    'تك': 'التكوين',
    'خر': 'الخروج',
    'اش': 'إشعياء',
    'اشعيا': 'إشعياء',
    'ار': 'إرميا',
    'ارميا': 'إرميا',
    'عب': 'العبرانيين',
    'يع': 'يعقوب',
  };
  // Standard Arabic abbreviations (old app's book table): "1 بط", "اف", "يون"…
  final abbr = _abbreviations[n.replaceAll(' ', '')];
  if (abbr != null) return bibleBookById(abbr);
  n = BibleDb.normalize(aliases[n] ?? n);
  var wants = [n];
  // "1 يوحنا" → "يوحنا الاولي" / "صموئيل الاول"
  final m = RegExp(r'^([123])\s*(.+)$').firstMatch(n);
  if (m != null) {
    const fem = ['الاولي', 'الثانيه', 'الثالثه'];
    const masc = ['الاول', 'الثاني', 'الثالث'];
    final i = int.parse(m.group(1)!) - 1;
    wants = ['${m.group(2)} ${fem[i]}', '${m.group(2)} ${masc[i]}'];
  }
  final books = [
    for (final g in [...otGroups, ...ntGroups]) ...g.books,
  ].where((b) => BibleDb.hasText(b.id));
  for (final w in wants) {
    for (final b in books) {
      if (_bookKey(b.name) == _bookKey(w)) return b;
    }
  }
  for (final w in wants) {
    for (final b in books) {
      if (_bookKey(b.name).startsWith(_bookKey(w))) return b;
    }
  }
  return null;
}

void openBookChapters(BuildContext context, BibleBook b) {
  Navigator.of(context).pushNamed(
    Routes.chapters,
    arguments: {'bookId': b.id, 'bookName': b.fullName, 'chapters': b.chapters},
  );
}

// ─────────────────────────── Screen ───────────────────────────
class BibleBooksScreen extends StatefulWidget {
  final String testament; // 'old' | 'new'
  const BibleBooksScreen({super.key, required this.testament});

  @override
  State<BibleBooksScreen> createState() => _BibleBooksScreenState();
}

class _BibleBooksScreenState extends State<BibleBooksScreen> {
  static Color get _trackBg => QC.adapt(const Color(0xFFEFE5D6));
  final _query = TextEditingController();
  late final List<GlobalKey> _keys;
  int _activeChip = 0;

  bool get _isNew => widget.testament == 'new';
  List<BookGroup> get _groups => _isNew ? ntGroups : otGroups;
  Color get _accent => _isNew ? QC.green : QC.brown;

  /// The page opens at once with its header, switch and search; the books
  /// are added after it has slid in, one section per frame, so neither the
  /// tap nor any frame waits on building all 48 books at once.
  int _shown = 0; // sections built so far

  Future<void> _revealSections() async {
    await routeOpened(context);
    while (mounted && _shown < _groups.length) {
      setState(() => _shown++);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// book id → finished chapters (user_data.db).
  Map<int, int> _readCounts = const {};

  @override
  void initState() {
    super.initState();
    _keys = List.generate(_groups.length, (_) => GlobalKey());
    ReadingDb.changes.addListener(_loadProgress);
    _loadProgress();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealSections();
    });
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_loadProgress);
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    try {
      final c = await ReadingDb.readCounts();
      if (mounted) setState(() => _readCounts = c);
    } catch (_) {}
  }

  void _jump(int i) {
    setState(() => _activeChip = i);
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  void _switch(bool toNew) {
    if (toNew == _isNew) return;
    Navigator.of(context).pushReplacementNamed(toNew ? Routes.nt : Routes.ot);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim();
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: _isNew ? 'العهد الجديد' : 'العهد القديم',
            subtitle: _isNew ? '٢٧ سفرًا' : '٤٨ سفرًا',
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _testamentSwitch(),
                        const SizedBox(height: 12),
                        _searchField(),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  _chips(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var i = 0;
                          i < (q.isNotEmpty ? _groups.length : _shown);
                          i++
                        )
                          ..._section(i, q),
                        if (_shown == 0 && q.isEmpty) QSkeleton.tiles(rows: 7),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _testamentSwitch() {
    Widget tab(String label, bool isNewTab) {
      final active = isNewTab == _isNew;
      return Expanded(
        child: GestureDetector(
          onTap: () => _switch(isNewTab),
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: active
                  ? (isNewTab ? QC.green : QC.brown)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: QT.kufi(15, c: active ? QC.white : QC.muted),
                ),
                if (!active) ...[
                  const SizedBox(width: 6),
                  QIcon(QI.chevron, size: 16, color: QC.muted, stroke: 2.2),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'التبديل بين العهدين',
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _trackBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            tab('العهد القديم', false),
            const SizedBox(width: 4),
            tab('العهد الجديد', true),
          ],
        ),
      ),
    );
  }

  Widget _searchField() => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.border, width: 1.5),
    ),
    child: Row(
      children: [
        QIcon(
          '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
          size: 20,
          color: QC.muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            style: QT.plex(15),
            cursorColor: QC.brown,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: 'ابحث عن سفر…',
              hintStyle: QT.plex(15, c: QC.faint),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _chips() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      children: [
        for (var i = 0; i < _groups.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _jump(i),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: i == _activeChip ? _accent : QC.surface,
                borderRadius: BorderRadius.circular(999),
                border: i == _activeChip ? null : Border.all(color: QC.border),
              ),
              alignment: Alignment.center,
              child: Text(
                _groups[i].chip,
                style: QT.plex(
                  13,
                  w: FontWeight.w600,
                  c: i == _activeChip ? QC.white : QC.text,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  List<Widget> _section(int i, String q) {
    final g = _groups[i];
    final books = q.isEmpty
        ? g.books
        : g.books.where((b) => b.name.contains(q)).toList();
    if (books.isEmpty) return [SizedBox(key: _keys[i])];
    return [
      if (i > 0) const SizedBox(height: 20),
      Column(
        key: _keys[i],
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const QCross(size: 14),
              const SizedBox(width: 8),
              Expanded(child: Text(g.title, style: QT.kufi(16))),
              Text(g.count, style: QT.plex(12, c: QC.muted)),
            ],
          ),
          const SizedBox(height: 10),
          // Two per row; both tiles of a row get the same height when a
          // long name wraps to two lines.
          Column(
            children: [
              for (var i = 0; i < books.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _bookTile(books[i])),
                      const SizedBox(width: 8),
                      Expanded(
                        child: i + 1 < books.length
                            ? _bookTile(books[i + 1])
                            : const SizedBox(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ];
  }

  Widget _bookTile(BibleBook b) => QCard(
    onTap: () => openBookChapters(context, b),
    radius: 14,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _isNew ? QC.greenSoft : QC.tan,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            arDigits(b.number),
            style: QT.plex(
              13,
              w: FontWeight.w700,
              c: _isNew ? QC.green : QC.brown,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.name, style: QT.kufi(14)),
              Text(b.subtitle, style: QT.plex(12, c: QC.muted)),
            ],
          ),
        ),
        ..._progressBadge(b),
      ],
    ),
  );

  /// "٥/٢٨" while reading, a check when the whole book is finished.
  List<Widget> _progressBadge(BibleBook b) {
    final n = _readCounts[b.id] ?? 0;
    if (n == 0 || b.chapters == 0) return const [];
    final done = n >= b.chapters;
    return [
      const SizedBox(width: 6),
      Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: done ? QC.green : QC.greenSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: done
            ? const QIcon(
                '<path d="M5 12l5 5 9-10"/>',
                size: 14,
                color: QC.white,
                stroke: 3,
              )
            : Text(
                '${arDigits(n)}/${arDigits(b.chapters)}',
                style: QT.plex(11, w: FontWeight.w700, c: QC.greenDark),
              ),
      ),
    ];
  }
}

/// Normalised Bible book abbreviations (old app's `book.abbreviation`,
/// plus common variants) → app book id. Keys have no spaces.
const _abbreviations = <String, int>{
  'تك': 1,
  'خر': 2,
  'لا': 3,
  'عد': 4,
  'تث': 5,
  'يش': 6,
  'قض': 7,
  'را': 8,
  '1صم': 9,
  '2صم': 10,
  '1مل': 11,
  '2مل': 12,
  '1اخ': 13,
  '2اخ': 14,
  'عز': 15,
  'نح': 16,
  'اس': 17,
  'اي': 18,
  'مز': 19,
  'ام': 20,
  'جا': 21,
  'نش': 22,
  'اش': 23,
  'ار': 24,
  'مرا': 25,
  'حز': 26,
  'دا': 27,
  'هو': 28,
  'يؤ': 29,
  'يوئيل': 29,
  'عا': 30,
  'عو': 31,
  'يون': 32,
  'يونان': 32,
  'مي': 33,
  'نا': 34,
  'حب': 35,
  'صف': 36,
  'حج': 37,
  'زك': 38,
  'ملا': 39,
  'مت': 49,
  'متي': 49,
  'مر': 50,
  'لو': 51,
  'يو': 52,
  'يوحنا': 52,
  'اع': 53,
  'رو': 54,
  '1كو': 55,
  '2كو': 56,
  'غل': 57,
  'اف': 58,
  'في': 59,
  'كو': 60,
  '1تس': 61,
  '2تس': 62,
  '1تي': 63,
  '2تي': 64,
  'تي': 65,
  'فل': 66,
  'عب': 67,
  'يع': 68,
  '1بط': 69,
  '2بط': 70,
  '1يو': 71,
  '2يو': 72,
  '3يو': 73,
  'يه': 74,
  'يهوذا': 74,
  'رؤ': 75,
};
