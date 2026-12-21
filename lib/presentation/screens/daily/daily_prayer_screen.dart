import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyPrayer.dc.html — the day's prayer (Daily.xml).
class DailyPrayerScreen extends StatelessWidget {
  const DailyPrayerScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'صلاة ارتجالية',
    has: (c) => c.prayer != null,
    copyText: (c) => DailyContent.paragraphs(c.prayer).join('\n\n'),
    builder: (context, scale, _, c) => [
      DailyHero(
        color: QC.brown,
        icon: QI.candle,
        label: 'صلاة اليوم',
        title: 'صلاة ارتجالية',
      ),
      DailyArticle(paragraphs: DailyContent.paragraphs(c.prayer), scale: scale),
    ],
  );
}
