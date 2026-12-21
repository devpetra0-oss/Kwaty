import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyFathers.dc.html — the day's saying of the fathers (Daily.xml).
class DailyFathersScreen extends StatelessWidget {
  const DailyFathersScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'أقوال الآباء',
    has: (c) => c.father != null,
    copyText: (c) => [
      ...DailyContent.paragraphs(c.father),
      if (c.fatherBy != null) '— ${c.fatherBy}',
    ].join('\n\n'),
    builder: (context, scale, _, c) => [
      DailyHero(
        color: QC.brown,
        icon: QI.quote,
        label: 'قول اليوم',
        title: 'أقوال الآباء',
      ),
      DailyArticle(
        paragraphs: DailyContent.paragraphs(c.father),
        scale: scale,
        footer: c.fatherBy == null ? null : DailySignature(c.fatherBy!),
      ),
    ],
  );
}
