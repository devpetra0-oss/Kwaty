import 'package:flutter/material.dart';
import '../../../data/services/content_db.dart';
import '../../design/q_kit.dart';
import '../bible/verse_favorites.dart' show prettyVerseRef;
import 'daily_common.dart';

/// DailyNewDay.dc.html — the day's verse + meditation (Daily.xml).
class DailyNewDayScreen extends StatelessWidget {
  const DailyNewDayScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'يوم جديد',
    has: (c) => c.meditation != null || c.ndVerse != null,
    verse: (c) => c.ndVerse,
    verseRef: (c) => c.ndRef,
    copyText: (c) => [
      if (c.ndVerse != null)
        '${c.ndVerse}${c.ndRef == null ? '' : '\n(${c.ndRef})'}',
      ...DailyContent.paragraphs(c.meditation),
    ].join('\n\n'),
    builder: (context, scale, _, c) => [
      DailyHero(
        color: QC.amber,
        icon: QI.sun,
        label: 'تأمل اليوم',
        title: 'يوم جديد',
      ),
      if (c.ndVerse != null)
        DailyQuote(
          text: c.ndVerse!,
          reference: c.ndRef == null ? '' : prettyVerseRef(c.ndRef!),
          scale: scale,
        ),
      if (c.meditation != null)
        DailyArticle(
          paragraphs: DailyContent.paragraphs(c.meditation),
          scale: scale,
        ),
    ],
  );
}
