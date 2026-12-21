import 'package:flutter/material.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';

/// Books.dc.html — الليتورجيا / كتب كنسية
class ChurchBooksScreen extends StatelessWidget {
  const ChurchBooksScreen({super.key});

  static const _agpeya =
      '<path d="M12 4v9M9 21l1.5-6.5L12 13l1.5 1.5L15 21"/><path d="M12 4c-1 0-3 3-3 6v3M12 4c1 0 3 3 3 6v3"/><path d="M5 6l1.5 1M19 6l-1.5 1M4 11h1.5M20 11h-1.5"/>';

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'الليتورجيا', subtitle: 'كتب كنسية'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'صلوات وتسابيح الكنيسة على مدار السنة',
                    style: QT.plex(14, c: QC.muted),
                  ),
                ),
                const SizedBox(height: 12),
                QListTile(
                  icon: _agpeya,
                  title: 'صلوات الأجبية',
                  subtitle: 'صلوات السواعي السبع',
                  onTap: () => Navigator.of(context).pushNamed(Routes.agpya),
                ),
                const SizedBox(height: 12),
                QListTile(
                  icon: QI.bible,
                  iconBg: QC.rose,
                  title: 'أسبوع الآلام',
                  subtitle: 'قراءات وصلوات البصخة المقدسة',
                  onTap: () => Navigator.of(context).pushNamed(Routes.holyWeek),
                ),
                const SizedBox(height: 12),
                QListTile(
                  icon: QI.candle,
                  iconBg: QC.greenSoft,
                  iconFg: QC.green,
                  title: 'أبصالية كيهك',
                  subtitle: 'تسابيح شهر كيهك',
                  onTap: () => Navigator.of(context).pushNamed(Routes.kiahk),
                ),
                const SizedBox(height: 12),
                QListTile(
                  icon: QI.star,
                  iconBg: QC.peach,
                  iconFg: QC.amber,
                  title: 'السنكسار',
                  subtitle: 'سير القديسين لكل يوم والدفنار',
                  onTap: () => Navigator.of(context).pushNamed(Routes.senksar),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
