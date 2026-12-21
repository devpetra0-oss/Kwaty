import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';

/// «ليك أنت» → «الكل» on the home: all the daily content and personal
/// pages in one list (the home shows only some of them per section).
class ForYouScreen extends StatelessWidget {
  const ForYouScreen({super.key});

  static const _iFathers =
      '<path d="M7 7h4v4c0 3-1.5 5-4 6M15 7h4v4c0 3-1.5 5-4 6"/>';

  @override
  Widget build(BuildContext context) {
    void go(String r) => Navigator.of(context).pushNamed(r);
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget item(
      String icon,
      String title,
      String subtitle,
      Color bg,
      Color fg,
      VoidCallback onTap,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: QListTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        iconBg: bg,
        iconFg: fg,
        onTap: onTap,
      ),
    );

    return QPage(
      child: Column(
        children: [
          const QHeader(
            title: 'ليك أنت',
            subtitle: 'كل حاجة يومية في مكان واحد',
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + bottom),
              children: [
                const QSectionTitle('كل يوم'),
                const SizedBox(height: 12),
                item(
                  QI.bible,
                  'آية اليوم',
                  'آية تعيش بيها النهاردة',
                  QC.tan,
                  QC.brown,
                  () => go(Routes.verse),
                ),
                item(
                  QI.sun,
                  'يوم جديد',
                  'فكرة لليوم',
                  QC.peach,
                  QC.amber,
                  () => go(Routes.dailyNewDay),
                ),
                item(
                  QI.target,
                  'تدريب يومي',
                  'خطوة عملية',
                  QC.greenSoft,
                  QC.green,
                  () => go(Routes.dailyTraining),
                ),
                item(
                  QI.candle,
                  'صلاة ارتجالية',
                  'كلّم ربنا',
                  QC.rose,
                  QC.brown,
                  () => go(Routes.dailyPrayer),
                ),
                item(
                  _iFathers,
                  'أقوال الآباء',
                  'من كنوز الآباء',
                  QC.tan,
                  QC.brown,
                  () => go(Routes.dailyFathers),
                ),
                item(
                  QI.smile,
                  'حياتي أحلى',
                  'نصايح للحياة',
                  QC.tan,
                  QC.ochre,
                  () => go(Routes.dailyLife),
                ),
                item(
                  QI.bulb,
                  'معلومة جديدة',
                  'اعرف أكتر',
                  QC.tan,
                  QC.cocoa,
                  () => go(Routes.dailyInfo),
                ),
                item(
                  QI.help,
                  'حاجة تحيّرك؟',
                  'إجابات لأسئلتك',
                  QC.tan,
                  QC.brown,
                  () => go(Routes.dailyPuzzle),
                ),
                const SizedBox(height: 8),
                const QSectionTitle('ليك أنت'),
                const SizedBox(height: 12),
                item(
                  QI.chat,
                  'سؤالك',
                  'اسأل وهنرد عليك',
                  QC.greenSoft,
                  QC.green,
                  () => go(Routes.ask),
                ),
                item(
                  QI.mail,
                  'بريدك اليومي',
                  'رسالة ليك كل يوم',
                  QC.tan,
                  QC.umber,
                  () => go(Routes.inbox),
                ),
                item(
                  QI.puzzle,
                  'آية تيك آواي',
                  'رتّب كلمات الآية واحفظها',
                  QC.greenPale,
                  QC.green,
                  () => go(Routes.takeaway),
                ),
                item(
                  QI.share,
                  'شارك التطبيق',
                  'ابعته لصحابك',
                  QC.tan,
                  QC.greenDeep,
                  () => SharePlus.instance.share(
                    ShareParams(
                      text:
                          'نزّل تطبيق قوتي — رسالتك اليومية من كنيسة مارجرجس بأسيوط',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
