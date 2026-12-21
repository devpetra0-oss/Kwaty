// Bible.dc.html — تبويب "الكتاب" داخل MainShell (بدون شريط التنقل السفلي).
import 'package:flutter/material.dart';
import '../../../data/services/reading_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'bible_books_screen.dart';

class BibleScreen extends StatelessWidget {
  const BibleScreen({super.key});

  static const _bookmark = '<path d="M6 3h12v18l-6-4-6 4z"/>';
  static const _calendar =
      '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return ColoredBox(
      color: QC.bg,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const QCross(size: 20),
                        const SizedBox(width: 10),
                        Text('الكتاب', style: QT.kufi(26, w: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'الكتاب المقدس والكتب المسيحية في مكان واحد',
                      style: QT.plex(14, c: QC.muted),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bible / Christian books
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _bigTab(
                              active: true,
                              icon: QI.bible,
                              title: 'الكتاب المقدس',
                              sub: 'العهدين القديم والجديد',
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _bigTab(
                              active: false,
                              icon: QI.books,
                              title: 'الكتب المسيحية',
                              sub: 'صلوات وتسابيح وكتب',
                              onTap: () => nav.pushNamed(Routes.library),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Search entry
                    QTap(
                      onTap: () => nav.pushNamed(Routes.search),
                      radius: 16,
                      child: Container(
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
                              child: Text(
                                'ابحث بموضوع أو كلمة أو شاهد…',
                                style: QT.plex(
                                  15,
                                  c: QC.adapt(const Color(0xFF9A8576)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Continue reading
                    const LastReadingCard(),
                    const SizedBox(height: 14),
                    // Testaments
                    Row(
                      children: [
                        Expanded(
                          child: _testament(
                            bg: QC.brown,
                            crossOpacity: 0.1,
                            title: 'العهد القديم',
                            sub: 'التكوين ← ملاخي',
                            subColor: QC.onBrownSoft,
                            onTap: () => nav.pushNamed(Routes.ot),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _testament(
                            bg: QC.green,
                            crossOpacity: 0.12,
                            title: 'العهد الجديد',
                            sub: 'متى ← الرؤيا',
                            subColor: QC.adapt(const Color(0xFFE6EFD6)),
                            onTap: () => nav.pushNamed(Routes.nt),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Favorites / readings
                    Row(
                      children: [
                        Expanded(
                          child: _smallLink(
                            QI.heart,
                            'آياتي المحفوظة',
                            () => nav.pushNamed(Routes.favorites),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _smallLink(
                            _calendar,
                            'القراءات اليومية',
                            () => nav.pushNamed(Routes.readings),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bigTab({
    required bool active,
    required String icon,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) => QCard(
    onTap: onTap,
    radius: 22,
    color: active ? QC.brown : QC.surface,
    borderWidth: active ? 0 : 1,
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
    child: Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: active ? QC.white.withValues(alpha: 0.16) : QC.tan,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: QIcon(icon, size: 32, color: active ? QC.white : QC.brown),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: QT.kufi(16, c: active ? QC.white : QC.text),
        ),
        const SizedBox(height: 10),
        Text(
          sub,
          textAlign: TextAlign.center,
          style: QT.plex(12, c: active ? QC.onBrownSoft : QC.muted),
        ),
      ],
    ),
  );

  Widget _testament({
    required Color bg,
    required double crossOpacity,
    required String title,
    required String sub,
    required Color subColor,
    required VoidCallback onTap,
  }) => QTap(
    onTap: onTap,
    radius: 20,
    child: Container(
      constraints: const BoxConstraints(minHeight: 96),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: -12,
            top: -12,
            child: QCross(size: 80, color: QC.white, opacity: crossOpacity),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 26),
                Text(
                  title,
                  style: QT.kufi(19, w: FontWeight.w800, c: QC.white),
                ),
                const SizedBox(height: 2),
                Text(sub, style: QT.plex(12, c: subColor)),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _smallLink(String icon, String label, VoidCallback onTap) => QCard(
    onTap: onTap,
    radius: 16,
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        QIcon(icon, size: 22, color: QC.brown),
        const SizedBox(width: 10),
        Flexible(
          child: Text(label, style: QT.plex(14, w: FontWeight.w600)),
        ),
      ],
    ),
  );
}

/// "كمّل من حيث وقفت" card (Bible tab + Chapters screen).
class ContinueReadingCard extends StatelessWidget {
  final String title;
  final String progressLabel;
  final double progress;
  final VoidCallback onTap;
  const ContinueReadingCard({
    super.key,
    required this.title,
    required this.progressLabel,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => QCard(
    onTap: onTap,
    radius: 20,
    borderColor: QC.greenBorder,
    borderWidth: 1.5,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        QIconBox(
          icon: BibleScreen._bookmark,
          size: 48,
          iconSize: 24,
          radius: 14,
          bg: QC.greenSoft,
          fg: QC.green,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'كمّل من حيث وقفت',
                style: QT.plex(12, w: FontWeight.w600, c: QC.green),
              ),
              const SizedBox(height: 4),
              Text(title, style: QT.kufi(16, w: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox(
                        height: 6,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(
                                color: QC.adapt(const Color(0xFFEFE5D6)),
                              ),
                            ),
                            FractionallySizedBox(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: progress.clamp(0.0, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: QC.green,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(progressLabel, style: QT.plex(11, c: QC.muted)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: QC.green,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text('كمّل', style: QT.kufi(14, c: QC.white)),
        ),
      ],
    ),
  );
}

// Keeps the helper import used for callers that open a book directly.
void openBibleBook(BuildContext context, int bookId) {
  final b = bibleBookById(bookId);
  if (b != null) openBookChapters(context, b);
}

/// "كمّل من حيث وقفت" with my real last position (any book). Before the
/// first reading it suggests starting with إنجيل متى.
class LastReadingCard extends StatefulWidget {
  const LastReadingCard({super.key});

  @override
  State<LastReadingCard> createState() => _LastReadingCardState();
}

class _LastReadingCardState extends State<LastReadingCard> {
  ReadingPosition? _pos;
  int _read = 0;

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
      final p = await ReadingDb.lastPosition();
      final read = p == null
          ? 0
          : (await ReadingDb.readChapters(p.book)).length;
      if (!mounted) return;
      setState(() {
        _pos = p;
        _read = read;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = _pos;
    final book = bibleBookById(p?.book ?? 49);
    final name = book?.fullName ?? 'إنجيل متى';
    final total = book?.chapters ?? 28;
    final chapter = p?.chapter ?? 1;
    final verse = p?.verse ?? 1;
    return ContinueReadingCard(
      title: p == null
          ? 'ابدأ بـ $name'
          : '$name ${arDigits(chapter)} : ${arDigits(verse)}',
      progressLabel: p == null
          ? '${arDigits(total)} أصحاح'
          : 'قريت ${arDigits(_read)} من ${arDigits(total)}',
      progress: total == 0 ? 0 : (_read / total).clamp(0.0, 1.0),
      onTap: () => Navigator.of(context).pushNamed(
        Routes.chapter,
        arguments: {
          'bookId': book?.id ?? 49,
          'bookName': name,
          'chapter': chapter,
          if (verse > 1) 'verse': verse,
        },
      ),
    );
  }
}
