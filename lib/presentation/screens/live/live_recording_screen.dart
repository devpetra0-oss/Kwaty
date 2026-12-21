// LiveRecording.dc.html — تسجيل سابق
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/q_kit.dart';
import 'live_common.dart';

class LiveRecordingScreen extends StatefulWidget {
  const LiveRecordingScreen({super.key});

  @override
  State<LiveRecordingScreen> createState() => _LiveRecordingScreenState();
}

class _LiveRecordingScreenState extends State<LiveRecordingScreen> {
  bool _playing = false;
  bool _audioOnly = false;

  static const _parts = [
    ('بداية الصلاة', '0:00:00'),
    ('القراءات', '0:35:10'),
    ('الإنجيل', '0:58:20'),
    ('العظة', '1:05:00'),
    ('التناول', '1:40:00'),
  ];

  // TODO(video): seek the recording's VideoPlayerController to [time]
  // (URL from ApiService.getLiveRecordings()).
  void _startFrom(String title, String time) {
    setState(() => _playing = true);
    qToast(context, 'هيبدأ من $title · $time');
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'قداس الأحد', subtitle: 'تسجيل · ٨ نوفمبر'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LivePoster(
                    height: 196,
                    radius: 20,
                    crossSize: 107,
                    overlay: [
                      Center(
                        child: LiveRoundButton(
                          size: 72,
                          iconSize: 26,
                          playing: _playing,
                          onTap: () => setState(() => _playing = !_playing),
                        ),
                      ),
                      const Positioned(
                        bottom: 10,
                        left: 12,
                        child: LiveDurationChip('2:05:00'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      LiveActionTile(
                        icon: LiveIcons.headphones,
                        label: 'صوت بس',
                        active: _audioOnly,
                        onTap: () => setState(() => _audioOnly = !_audioOnly),
                      ),
                      const SizedBox(width: 8),
                      LiveActionTile(
                        icon: LiveIcons.download,
                        label: 'تحميل',
                        onTap: () => qToast(context, 'التحميل هيتفعّل قريب'),
                      ),
                      const SizedBox(width: 8),
                      LiveActionTile(
                        icon: QI.share,
                        label: 'مشاركة',
                        onTap: () => SharePlus.instance.share(
                          ShareParams(
                            text:
                                'اسمع التسجيل من كنيسة مارجرجس بأسيوط على تطبيق قوتي',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  QCard(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 6),
                        const QSectionTitle('أجزاء القداس', size: 16),
                        const SizedBox(height: 2),
                        Text(
                          'دوس على أي جزء تبدأ منه على طول',
                          style: QT.plex(12.5, c: QC.muted),
                        ),
                        const SizedBox(height: 4),
                        for (var i = 0; i < _parts.length; i++)
                          _part(
                            _parts[i].$1,
                            _parts[i].$2,
                            i < _parts.length - 1,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _part(String title, String time, bool divider) => InkWell(
    onTap: () => _startFrom(title, time),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: QC.border)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: QC.tan,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: QIcon(
              '<path d="M8 5l11 7-11 7z" fill="#6E2A16"/>',
              size: 14,
              color: QC.brown,
              stroke: 0,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: QT.plex(15, w: FontWeight.w600)),
          ),
          Text(
            time,
            textDirection: TextDirection.ltr,
            style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
          ),
        ],
      ),
    ),
  );
}
