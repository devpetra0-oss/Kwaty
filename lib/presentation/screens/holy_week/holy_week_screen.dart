import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../../data/services/coptic_date.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../common/liturgy_reader_screen.dart';
import '../verse/verse_screen.dart' show arabicDateLabel, toArabicDigits;

/// أسبوع الآلام — the days and nights of البصخة المقدسة with their hours,
/// from the old app's database. Marks the current one during Holy Week.
class HolyWeekScreen extends StatefulWidget {
  const HolyWeekScreen({super.key});

  /// Which day/night (DN order 1–11) is now, or null outside Holy Week.
  /// 1 أحد الشعانين, 2 ليلة الاثنين, 3 الاثنين … 10 ليلة الجمعة, 11 الجمعة.
  static int? currentOrder(DateTime now) {
    final easter = CopticDate.easter(now.year);
    final today = DateTime(now.year, now.month, now.day);
    final palm = DateTime(easter.year, easter.month, easter.day - 7);
    final k = DateTime(
      today.year,
      today.month,
      today.day,
    ).difference(palm).inDays; // 0 = Sunday … 5 = Friday
    if (k < 0 || k > 5) return null;
    final night = now.hour >= 18;
    if (night && k < 5) return 2 + 2 * k; // the eve of the next day
    if (night && k == 5) return null; // Friday night → سبت النور (not in DB)
    return 1 + 2 * k;
  }

  @override
  State<HolyWeekScreen> createState() => _HolyWeekScreenState();
}

class _HolyWeekScreenState extends State<HolyWeekScreen> {
  static const _moon =
      '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>';

  List<(LiturgyItem, List<LiturgyItem>)>? _days;
  bool _failed = false;
  final _order = <int, int>{}; // day id → position (1–11)

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final d = await HolyWeekDb.days();
      if (!mounted) return;
      setState(() {
        _days = d;
        for (var i = 0; i < d.length; i++) {
          _order[d[i].$1.id] = i + 1;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _openDay((LiturgyItem, List<LiturgyItem>) d) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => _HolyWeekDayScreen(day: d)));

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'أسبوع الآلام', subtitle: 'البصخة المقدسة'),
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
            Text('مقدرناش نفتح أسبوع الآلام', style: QT.plex(15, c: QC.muted)),
            const SizedBox(height: 14),
            QButton.outline(label: 'حاول تاني', onTap: _load, height: 44),
          ],
        ),
      );
    }
    final days = _days;
    if (days == null) {
      return QSkeleton.fill(QSkeleton.list(count: 7));
    }
    final now = DateTime.now();
    final current = HolyWeekScreen.currentOrder(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _hero(now, current == null ? null : days[current - 1]),
        const SizedBox(height: 20),
        const QSectionTitle('أيام وليالي البصخة'),
        const SizedBox(height: 12),
        for (final d in days) ...[
          _dayTile(d, isNow: _order[d.$1.id] == current),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _hero(DateTime now, (LiturgyItem, List<LiturgyItem>)? today) {
    var easter = CopticDate.easter(now.year);
    if (DateTime(now.year, now.month, now.day).isAfter(easter)) {
      easter = CopticDate.easter(now.year + 1);
    }
    final palm = DateTime(easter.year, easter.month, easter.day - 7);
    final friday = DateTime(easter.year, easter.month, easter.day - 2);
    return QTap(
      radius: 24,
      onTap: today == null ? null : () => _openDay(today),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          color: QC.brownDark,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: -34,
                top: -32,
                child: QCross(size: 110, color: QC.white, opacity: 0.08),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  QPill(
                    today == null
                        ? 'البصخة ${toArabicDigits(easter.year)}'
                        : 'النهاردة',
                    bg: QC.gold,
                    fg: QC.brownDark,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    today?.$1.name ?? 'قراءات وصلوات البصخة المقدسة',
                    style: QT.kufi(20, w: FontWeight.w800, c: QC.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    today != null
                        ? '${toArabicDigits(today.$2.length)} سواعي وصلوات · دوس وابدأ'
                        : 'من ${arabicDateLabel(palm)} لـ ${arabicDateLabel(friday)}',
                    style: QT.plex(13, c: QC.onBrownSoft, h: 1.5),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayTile((LiturgyItem, List<LiturgyItem>) d, {required bool isNow}) {
    final night = d.$1.name.startsWith('ليلة');
    final n = _order[d.$1.id] ?? 0;
    return QCard(
      onTap: () => _openDay(d),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: isNow ? QC.gold : QC.border,
      borderWidth: isNow ? 1.5 : 1,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: night ? QC.brownDeep : QC.peach,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: night
                ? QIcon(_moon, size: 20, color: QC.goldSoft)
                : QIcon(QI.sun, size: 22, color: QC.amber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.$1.name, style: QT.kufi(15)),
                const SizedBox(height: 2),
                Text(
                  '${toArabicDigits(d.$2.length)} سواعي وصلوات',
                  style: QT.plex(12.5, c: QC.muted),
                ),
              ],
            ),
          ),
          if (isNow)
            QPill(
              'النهاردة',
              bg: QC.gold,
              fg: QC.brownDark,
              fontSize: 11,
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            )
          else
            Text(toArabicDigits(n), style: QT.kufi(14, c: QC.faint)),
          const SizedBox(width: 6),
          QIcon(QI.chevron, size: 18, color: QC.muted, stroke: 2),
        ],
      ),
    );
  }
}

/// The hours (services) of one day or night.
class _HolyWeekDayScreen extends StatelessWidget {
  final (LiturgyItem, List<LiturgyItem>) day;
  const _HolyWeekDayScreen({required this.day});

  @override
  Widget build(BuildContext context) {
    final (d, hours) = day;
    return QPage(
      child: Column(
        children: [
          QHeader(title: d.name, subtitle: 'أسبوع الآلام'),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: hours.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final h = hours[i];
                return QCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LiturgyReaderScreen(
                        title: h.name,
                        subtitle: d.name,
                        load: () => HolyWeekDb.hour(h.id),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: QC.tan,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          toArabicDigits(i + 1),
                          style: QT.plex(13, w: FontWeight.w700, c: QC.brown),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(h.name, style: QT.kufi(14.5)),
                            if (h.subtitle != null && h.subtitle!.isNotEmpty)
                              Text(
                                h.subtitle!,
                                style: QT.plex(12, c: QC.muted),
                              ),
                          ],
                        ),
                      ),
                      QIcon(QI.chevron, size: 18, color: QC.muted, stroke: 2),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
