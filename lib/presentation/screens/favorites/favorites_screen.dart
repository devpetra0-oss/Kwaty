import 'package:flutter/material.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../bible/bible_books_screen.dart';

/// Favorites.dc.html — آياتي المحفوظة.
/// The verses saved from the chapter screen / search (user_data.db).
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  static const _trash =
      '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>';
  static const _pen = '<path d="M4 20h4L19 9l-4-4L4 16z"/>';
  static const _filters = [
    'الكل',
    'العهد الجديد',
    'العهد القديم',
    'فيها ملاحظات',
  ];
  static List<Color> get _accents => [QC.gold, QC.green, QC.brown];

  int _filter = 0;
  List<VerseBookmark>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    ReadingDb.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ReadingDb.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await ReadingDb.bookmarks();
      if (mounted) {
        setState(() {
          _items = b;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  static const _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  String _ar(int n) =>
      n.toString().split('').map((d) => _arDigits[int.parse(d)]).join();

  String _ref(VerseBookmark f) =>
      '${bibleBookById(f.book)?.shortName ?? ''} ${_ar(f.chapter)} : ${_ar(f.verse)}';

  String _when(DateTime t) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(t.year, t.month, t.day)).inDays;
    if (days <= 0) return 'اتحفظت النهاردة';
    if (days == 1) return 'اتحفظت امبارح';
    if (days == 2) return 'اتحفظت من يومين';
    if (days < 7) return 'اتحفظت من ${_ar(days)} أيام';
    if (days < 14) return 'اتحفظت من أسبوع';
    if (days < 30) return 'اتحفظت من ${_ar(days ~/ 7)} أسابيع';
    if (days < 60) return 'اتحفظت من شهر';
    return 'اتحفظت من ${_ar(days ~/ 30)} شهور';
  }

  List<VerseBookmark> get _visible {
    final items = _items ?? const <VerseBookmark>[];
    return switch (_filter) {
      1 => items.where((f) => f.newTestament).toList(),
      2 => items.where((f) => !f.newTestament).toList(),
      3 => items.where((f) => f.note != null).toList(),
      _ => items,
    };
  }

  void _open(VerseBookmark f) => Navigator.of(context).pushNamed(
    Routes.chapter,
    arguments: {
      'bookId': f.book,
      'bookName': bibleBookById(f.book)?.fullName ?? '',
      'chapter': f.chapter,
      'verse': f.verse,
    },
  );

  Future<void> _editNote(VerseBookmark f) async {
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: QC.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NoteSheet(title: _ref(f), note: f.note),
    );
    if (saved == null) return;
    try {
      await ReadingDb.setBookmarkNote(f.book, f.chapter, f.verse, saved);
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نحفظ الملاحظة، جرّب تاني');
    }
  }

  Future<void> _remove(VerseBookmark f) async {
    await ReadingDb.removeBookmark(f.book, f.chapter, f.verse);
    if (!mounted) return;
    qToast(context, 'اتشالت من المحفوظات');
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    final total = _items?.length ?? 0;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'آياتي المحفوظة',
            subtitle: total == 0
                ? 'لسه مفيش آيات'
                : total == 1
                ? 'آية واحدة'
                : '${_ar(total)} آيات',
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                for (var i = 0; i < _filters.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _chip(i),
                ],
              ],
            ),
          ),
          Expanded(child: _body(list)),
        ],
      ),
    );
  }

  Widget _body(List<VerseBookmark> list) {
    if (_failed) {
      return Center(
        child: Text(
          'مقدرناش نفتح آياتك المحفوظة',
          style: QT.plex(14, c: QC.muted),
        ),
      );
    }
    if (_items == null) {
      return QSkeleton.fill(
        QSkeleton.list(count: 6, height: 96, leading: false),
      );
    }
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _items!.isEmpty
                ? 'لسه ما حفظتش آيات.\nوانت بتقرا، دوس على الآية واختار «حفظ».'
                : 'مفيش آيات هنا لسه',
            textAlign: TextAlign.center,
            style: QT.plex(14, c: QC.muted, h: 1.8),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _card(list[i], _accents[i % _accents.length]),
    );
  }

  Widget _chip(int i) {
    final on = i == _filter;
    return GestureDetector(
      onTap: () => setState(() => _filter = i),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(999),
          border: on ? null : Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: Text(
          _filters[i],
          style: QT.plex(13, w: FontWeight.w600, c: on ? QC.white : QC.text),
        ),
      ),
    );
  }

  Widget _smallBtn(
    String icon,
    Color color,
    String label,
    VoidCallback onTap,
  ) => Semantics(
    button: true,
    label: label,
    child: QTap(
      onTap: onTap,
      radius: 12,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: QIcon.raw(icon, size: 18, color: color),
      ),
    ),
  );

  Widget _card(VerseBookmark f, Color accent) {
    final ref = _ref(f);
    return GestureDetector(
      onTap: () => _open(f),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: QC.border),
        ),
        child: Stack(
          children: [
            // inset -4px 0 0 accent → 4px stripe on the right edge
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: 4,
              child: ColoredBox(color: accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(f.text, style: QT.amiri(18, h: 1.85)),
                  if (f.note != null) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => _editNote(f),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: QC.tan,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            QIcon.raw(_pen, size: 16, color: QC.amber),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                f.note!,
                                style: QT.plex(13, c: const Color(0xFF6B4A2E)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ref,
                              style: QT.plex(
                                14,
                                w: FontWeight.w700,
                                c: QC.brown,
                              ),
                            ),
                            Text(
                              _when(f.createdAt),
                              style: QT.plex(12, c: QC.muted),
                            ),
                          ],
                        ),
                      ),
                      if (f.note == null) ...[
                        _smallBtn(
                          _pen,
                          QC.amber,
                          'أضف ملاحظة',
                          () => _editNote(f),
                        ),
                        const SizedBox(width: 6),
                      ],
                      _smallBtn(
                        QI.share,
                        QC.brown,
                        'مشاركة',
                        () => Navigator.of(context).pushNamed(
                          Routes.verseShare,
                          arguments: {'verse': f.text, 'reference': ref},
                        ),
                      ),
                      const SizedBox(width: 6),
                      _smallBtn(
                        _trash,
                        QC.muted,
                        'إزالة من المحفوظات',
                        () => _remove(f),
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

/// The note editor sheet. Owns its text controller, so the controller lives
/// until the sheet has finished closing (disposing it right after the sheet
/// returned threw "used after being disposed" during the close animation).
class _NoteSheet extends StatefulWidget {
  final String title;
  final String? note;
  const _NoteSheet({required this.title, this.note});

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _ctrl = TextEditingController(text: widget.note ?? '');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QSectionTitle('ملاحظة على ${widget.title}'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: QC.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: QC.border, width: 1.5),
            ),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              maxLines: 4,
              minLines: 2,
              maxLength: 300,
              style: QT.plex(15),
              cursorColor: QC.brown,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                hintText: 'مثلًا: افتكرها وقت القلق',
                hintStyle: QT.plex(15, c: QC.faint),
              ),
            ),
          ),
          const SizedBox(height: 14),
          QButton(
            label: 'حفظ الملاحظة',
            onTap: () => Navigator.of(context).pop(_ctrl.text),
          ),
          if (widget.note != null) ...[
            const SizedBox(height: 8),
            QButton.outline(
              label: 'امسح الملاحظة',
              height: 44,
              onTap: () => Navigator.of(context).pop(''),
            ),
          ],
        ],
      ),
    ),
  );
}
