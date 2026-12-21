import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyInfo.dc.html — the day's «هل تعلم؟» (Daily.xml).
class DailyInfoScreen extends StatelessWidget {
  const DailyInfoScreen({super.key});

  /// Most days are titled «هل تعلم»; some name the term explained
  /// (e.g. «كيرياليسون»).
  static String _label(DailyContent c) {
    final t = c.infoTitle?.trim();
    if (t == null || t.isEmpty || t.startsWith('هل تعلم')) return 'هل تعلم؟';
    return t;
  }

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'معلومة جديدة',
    has: (c) => c.info != null,
    copyText: (c) =>
        '${_label(c)}\n\n${DailyContent.paragraphs(c.info).join('\n\n')}',
    builder: (context, scale, _, c) => [
      DailyHero(
        color: QC.cocoa,
        icon: QI.bulb,
        label: _label(c),
        title: 'معلومة جديدة',
      ),
      DailyArticle(paragraphs: DailyContent.paragraphs(c.info), scale: scale),
    ],
  );
}
