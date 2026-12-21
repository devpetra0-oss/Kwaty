import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyPuzzle.dc.html — «حاجة تحيّر»: the day's question and its answer
/// (Daily.xml, as in the old app's «حاجة تحير»).
class DailyPuzzleScreen extends StatelessWidget {
  const DailyPuzzleScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'حاجة تحيّر',
    has: (c) => c.question != null && c.answer != null,
    copyText: (c) =>
        '${c.question}\n\n${DailyContent.paragraphs(c.answer).join('\n\n')}',
    builder: (context, scale, _, c) => [
      DailyHero(
        color: QC.brown,
        icon: QI.help,
        label: 'سؤال اليوم',
        title: 'حاجة تحيّر',
        extra: Text(
          c.question!,
          style: QT.kufi(21, w: FontWeight.w800, c: QC.white, h: 1.6),
        ),
      ),
      DailyArticle(paragraphs: DailyContent.paragraphs(c.answer), scale: scale),
    ],
  );
}
