import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../navigation/app_router.dart';
import '../../design/feast_decor.dart';
import '../../design/q_kit.dart';
import '../main_shell.dart';
import 'journey_path.dart';
// جدول قرايتي (مستخبي لحد النسخة الجاية)
// import '../reading_schedule/schedule_home_card.dart';
import 'verse_hero_card.dart';
import '../verse/verse_screen.dart' show arabicDateLabel;
import '../bible/verse_favorites.dart' show prettyVerseRef;
import '../../../data/services/app_config.dart';
import '../../../data/services/content_db.dart';

/// Main.dc.html — tab 0 inside MainShell (bottom nav lives in the shell).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _iFathers =
      '<path d="M7 7h4v4c0 3-1.5 5-4 6M15 7h4v4c0 3-1.5 5-4 6"/>';

  @override
  Widget build(BuildContext context) {
    void go(String r) => Navigator.of(context).pushNamed(r);
    final hour = DateTime.now().hour;
    final greeting = (hour >= 4 && hour < 12) ? 'صباح الخير' : 'مساء الخير';

    return ColoredBox(
      color: QC.bg,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: QC.brownDark.withValues(alpha: 0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(greeting, style: QT.plex(13, c: QC.muted)),
                        Text(
                          'أهلاً بيك في قوتي',
                          style: QT.kufi(19, w: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  QSquareButton(
                    icon: QI.star,
                    iconSize: 21,
                    iconColor: QC.brown,
                    semantic: 'المفضلة',
                    onTap: () => go(Routes.favorites),
                  ),
                  const SizedBox(width: 8),
                  QSquareButton(
                    icon: QI.bell,
                    iconSize: 21,
                    iconColor: QC.brown,
                    semantic: 'الإشعارات',
                    onTap: () => go(Routes.inbox),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── Verse of the day
              _VerseHero(onTap: () => go(Routes.verse)),
              const SizedBox(height: 18),

              // ── رحلتك النهاردة
              JourneyPath(onOpen: go),
              const SizedBox(height: 14),

              // ── جدول قرايتي: مستخبي لحد النسخة الجاية. شيل الكومنت يرجع.
              // const ScheduleHomeCard(),
              // const SizedBox(height: 18),
              const SizedBox(height: 4),

              // ── اقرأ واتأمل
              QSectionTitle(
                'اقرأ واتأمل',
                action: 'الكل',
                onAction: () => go(Routes.library),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _GridItem(
                      icon: QI.bible,
                      label: 'الكتاب المقدس',
                      onTap: () => MainShell.goTo(context, 1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _GridItem(
                      icon: _iFathers,
                      label: 'أقوال الآباء',
                      onTap: () => go(Routes.dailyFathers),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _GridItem(
                      icon: QI.books,
                      label: 'كتب كنسية',
                      onTap: () => go(Routes.library),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _GridItem(
                      icon: QI.music,
                      label: 'ترانيم',
                      onTap: () => MainShell.goTo(context, 2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── آية تيك آواي
              _TakeAwayBanner(onTap: () => go(Routes.takeaway)),
              const SizedBox(height: 18),

              // ── ليك أنت
              QSectionTitle(
                'ليك أنت',
                action: 'الكل',
                onAction: () => go(Routes.forYou),
              ),
              const SizedBox(height: 12),
              _grid2([
                _ForYouCard(
                  icon: QI.help,
                  bg: QC.brown,
                  title: 'حاجة تحيّرك؟',
                  subtitle: 'إجابات لأسئلتك',
                  onTap: () => go(Routes.dailyPuzzle),
                ),
                _ForYouCard(
                  icon: QI.chat,
                  bg: QC.green,
                  title: 'سؤالك',
                  subtitle: 'اسأل وهنرد عليك',
                  onTap: () => go(Routes.ask),
                ),
                _ForYouCard(
                  icon: QI.smile,
                  bg: QC.ochre,
                  title: 'حياتي أحلى',
                  subtitle: 'نصايح للحياة',
                  onTap: () => go(Routes.dailyLife),
                ),
                _ForYouCard(
                  icon: QI.bulb,
                  bg: QC.cocoa,
                  title: 'معلومة جديدة',
                  subtitle: 'اعرف أكتر',
                  onTap: () => go(Routes.dailyInfo),
                ),
                _ForYouCard(
                  icon: QI.mail,
                  bg: QC.umber,
                  title: 'بريدك اليومي',
                  subtitle: 'رسالة ليك كل يوم',
                  onTap: () => go(Routes.inbox),
                ),
                _ForYouCard(
                  icon: QI.share,
                  bg: QC.greenDeep,
                  title: 'شارك التطبيق',
                  subtitle: 'ابعته لصحابك',
                  onTap: () => SharePlus.instance.share(
                    ShareParams(
                      text:
                          'نزّل تطبيق قوتي — رسالتك اليومية من كنيسة مارجرجس بأسيوط',
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid2(List<Widget> items) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: items[i]),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < items.length ? items[i + 1] : const SizedBox(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// «آية اليوم» card — today's verse from Daily.xml (content.db).
class _VerseHero extends StatefulWidget {
  final VoidCallback onTap;
  const _VerseHero({required this.onTap});

  @override
  State<_VerseHero> createState() => _VerseHeroState();
}

class _VerseHeroState extends State<_VerseHero> {
  String? _verse, _ref;

  @override
  void initState() {
    super.initState();
    DailyDb.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DailyDb.changes.removeListener(_load);
    super.dispose();
  }

  void _load() {
    DailyDb.forDate(DateTime.now(), has: (c) => c.verse != null)
        .then((c) {
          if (mounted && c != null) {
            setState(() {
              _verse = c.verse;
              _ref = c.verseRef;
            });
          }
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    // Christmas theme on (from the app config): the splash's look, still.
    final christmas = AppConfig.activeFeast == 'christmas';
    if (!christmas) {
      // Year-round look (the "وعد ربنا" design), with today's verse.
      return VerseHeroCard(
        verse: _verse ?? '…',
        reference: _ref == null ? '' : prettyVerseRef(_ref!),
        onTap: onTap,
      );
    }
    return QTap(
      onTap: onTap,
      radius: 24,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: ChristmasCardDecor.gradient,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: ChristmasCardDecor.layer()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      QPill(
                        'آية اليوم',
                        bg: QC.gold,
                        fg: QC.brownDark,
                        fontSize: 12,
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                      ),
                      Text(
                        arabicDateLabel(DateTime.now()),
                        style: QT.plex(12, c: QC.onBrownSoft),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _verse ?? '…',
                    style: QT.kufi(15, w: FontWeight.w600, c: QC.white, h: 1.8),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _ref == null ? '' : prettyVerseRef(_ref!),
                        style: QT.plex(13, c: QC.onBrownSoft),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'اقرأ وشارك',
                            style: QT.plex(13, w: FontWeight.w600, c: QC.white),
                          ),
                          const SizedBox(width: 6),
                          const QIcon(
                            QI.chevron,
                            size: 18,
                            color: QC.white,
                            stroke: 2.2,
                          ),
                        ],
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

class _GridItem extends StatelessWidget {
  final String icon, label;
  final VoidCallback onTap;
  const _GridItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => QTap(
    onTap: onTap,
    radius: 18,
    child: Column(
      children: [
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: QC.tan,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: QIcon(icon, size: 28, color: QC.brown),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: QT.plex(13, w: FontWeight.w600, h: 1.3),
        ),
      ],
    ),
  );
}

class _TakeAwayBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _TakeAwayBanner({required this.onTap});

  @override
  Widget build(BuildContext context) => QCard(
    onTap: onTap,
    color: QC.greenPale,
    borderColor: QC.greenBorder,
    radius: 20,
    child: Row(
      children: [
        QIconBox(
          icon: QI.puzzle,
          size: 52,
          iconSize: 28,
          radius: 16,
          bg: QC.green,
          fg: QC.white,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('آية تيك آواي', style: QT.kufi(15, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                'رتّب كلمات الآية واحفظها وانت بتلعب',
                style: QT.plex(13, c: QC.greenText),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: QC.green,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text('العب', style: QT.kufi(13, c: QC.white)),
        ),
      ],
    ),
  );
}

class _ForYouCard extends StatelessWidget {
  final String icon, title, subtitle;
  final Color bg;
  final VoidCallback onTap;
  const _ForYouCard({
    required this.icon,
    required this.bg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => QCard(
    onTap: onTap,
    radius: 16,
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        QIconBox(
          icon: icon,
          size: 38,
          iconSize: 20,
          bg: bg,
          fg: QC.white,
          circle: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: QT.kufi(13)),
              const SizedBox(height: 1),
              Text(subtitle, style: QT.plex(11.5, c: QC.muted)),
            ],
          ),
        ),
      ],
    ),
  );
}
