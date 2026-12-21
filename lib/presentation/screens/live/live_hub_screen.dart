// LiveHub.dc.html — البث المباشر
import 'package:flutter/material.dart';

import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'live_common.dart';

class LiveHubScreen extends StatelessWidget {
  const LiveHubScreen({super.key});

  static const _upcoming = ['vespers-16', 'youth-20', 'liturgy-22'];
  static const _upcomingWhen = ['النهاردة', 'الجمعة', 'الأحد'];

  @override
  Widget build(BuildContext context) {
    final store = LiveReminderStore.instance;
    return QPage(
      child: Column(
        children: [
          const QHeader(
            title: 'البث المباشر',
            subtitle: 'كنيسة مارجرجس · أسيوط',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _liveCard(context),
                  const SizedBox(height: 16),
                  ListenableBuilder(
                    listenable: store,
                    builder: (context, _) => _upcomingCard(context, store),
                  ),
                  const SizedBox(height: 16),
                  _recordings(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _liveCard(BuildContext context) => QCard(
    radius: 24,
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
    onTap: () => Navigator.of(context).pushNamed(Routes.livePlayer),
    child: Column(
      children: [
        const LivePoster(
          height: 186,
          radius: 18,
          crossSize: 102,
          overlay: [
            Positioned(top: 12, right: 12, child: LiveBadge()),
            Center(child: LiveRoundButton(size: 72, iconSize: 26)),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'القداس الإلهي',
                      style: QT.kufi(18, w: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        QIcon(QI.eye, size: 14, color: QC.muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '٢٣٤ بيتابعوا · بدأ من ساعة',
                            style: QT.plex(12.5, c: QC.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: QC.brown,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text('شاهد دلوقتي', style: QT.kufi(14, c: QC.white)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _upcomingCard(BuildContext context, LiveReminderStore store) => QCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: QSectionTitle(
            'جاي قريب',
            size: 16,
            action: 'المواعيد كلها',
            onAction: () =>
                Navigator.of(context).pushNamed(Routes.liveSchedule),
          ),
        ),
        for (var i = 0; i < _upcoming.length; i++)
          _upcomingRow(
            context,
            store,
            liveEventById(_upcoming[i]),
            _upcomingWhen[i],
            i < _upcoming.length - 1,
          ),
      ],
    ),
  );

  Widget _upcomingRow(
    BuildContext context,
    LiveReminderStore store,
    LiveEvent e,
    String when,
    bool divider,
  ) {
    final on = store.of(e.id).on;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: QC.border)) : null,
      ),
      child: Row(
        children: [
          const QIconBox(icon: QI.church, size: 42, iconSize: 20, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title, style: QT.plex(15, w: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('$when · ${e.time}', style: QT.plex(12.5, c: QC.muted)),
              ],
            ),
          ),
          QTap(
            radius: 12,
            onTap: () {
              store.toggle(e.id);
              qToast(
                context,
                on ? 'اتلغى التذكير' : 'هنفكّرك قبل ${e.title} بساعة',
              );
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: on ? QC.greenSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: on ? null : Border.all(color: QC.brown, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  on
                      ? QIcon(
                          LiveIcons.check,
                          size: 14,
                          color: QC.green,
                          stroke: 3,
                        )
                      : QIcon(QI.bell, size: 14, color: QC.brown, stroke: 2),
                  const SizedBox(width: 4),
                  Text(
                    on ? 'هنفكّرك' : 'ذكّرني',
                    style: QT.kufi(13, c: on ? QC.green : QC.brown),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recordings(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // "الكل" — no full recordings list in the design yet.
      const QSectionTitle('تسجيلات سابقة', size: 16, action: 'الكل'),
      const SizedBox(height: 10),
      Row(
        children: [
          _recording(context, 'قداس الأحد', '٨ نوفمبر', '2:05:00'),
          const SizedBox(width: 12),
          _recording(context, 'عشية السبت', '٧ نوفمبر', '1:10:00'),
        ],
      ),
    ],
  );

  Widget _recording(
    BuildContext context,
    String title,
    String date,
    String dur,
  ) => Expanded(
    child: GestureDetector(
      onTap: () => Navigator.of(context).pushNamed(Routes.liveRecording),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LivePoster(
            height: 96,
            radius: 14,
            crossSize: 52,
            overlay: [
              const Center(child: LiveRoundButton(size: 56, iconSize: 22)),
              Positioned(bottom: 10, left: 12, child: LiveDurationChip(dur)),
            ],
          ),
          const SizedBox(height: 8),
          Text(title, style: QT.plex(14, w: FontWeight.w700)),
          Text(date, style: QT.plex(12, c: QC.muted)),
        ],
      ),
    ),
  );
}
