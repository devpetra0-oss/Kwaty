// LiveFullscreen.dc.html — البث بالعرض (844×390 landscape)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/q_kit.dart';
import 'live_common.dart';

class LiveFullscreenScreen extends StatefulWidget {
  const LiveFullscreenScreen({super.key});

  @override
  State<LiveFullscreenScreen> createState() => _LiveFullscreenScreenState();
}

class _LiveFullscreenScreenState extends State<LiveFullscreenScreen> {
  bool _playing = true;
  bool _muted = false;
  bool _audioOnly = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // TODO(video): drive the shared VideoPlayerController (play/pause/volume)
  // once playback is wired — see LivePoster.
  void _togglePlay() => setState(() => _playing = !_playing);

  Widget _ctrl(
    String icon,
    String label,
    VoidCallback onTap, {
    double stroke = 2,
  }) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: QIcon(icon, size: 20, color: QC.white, stroke: stroke),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, c) => Stack(
          fit: StackFit.expand,
          children: [
            LivePoster(
              height: c.maxHeight,
              width: c.maxWidth,
              crossSize: c.maxHeight * 0.55,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x8C000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x99000000),
                  ],
                  stops: [0, 0.3, 0.65, 1],
                ),
              ),
            ),
            // Top bar
            Positioned(
              top: 18,
              left: 24,
              right: 24,
              child: Row(
                children: [
                  const LiveBadge(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'القداس الإلهي',
                          style: QT.kufi(17, w: FontWeight.w800, c: QC.white),
                        ),
                        Text(
                          'بنقرا دلوقتي: الإنجيل · مت ٥ : ١-١٦',
                          style: QT.plex(12, c: const Color(0xCCFFFFFF)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const QIcon(QI.eye, size: 14, color: QC.white),
                        const SizedBox(width: 6),
                        Text(
                          '٢٣٤',
                          style: QT.plex(12, w: FontWeight.w700, c: QC.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: LiveRoundButton(
                size: 68,
                iconSize: 28,
                playing: _playing,
                onTap: _togglePlay,
              ),
            ),
            // Bottom controls
            Positioned(
              left: 24,
              right: 24,
              bottom: 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Live → progress always full.
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: QC.red,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _ctrl(
                        _playing ? LiveIcons.pauseFill : LiveIcons.playFill,
                        _playing ? 'إيقاف مؤقت' : 'تشغيل',
                        _togglePlay,
                        stroke: 0,
                      ),
                      const SizedBox(width: 10),
                      _ctrl(
                        _muted ? LiveIcons.volumeOff : LiveIcons.volume,
                        'الصوت',
                        () => setState(() => _muted = !_muted),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () {
                          setState(() => _audioOnly = !_audioOnly);
                          qToast(
                            context,
                            _audioOnly ? 'شغّال صوت بس' : 'رجع الفيديو',
                          );
                        },
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: _audioOnly
                                ? const Color(0x40FFFFFF)
                                : const Color(0x1FFFFFFF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const QIcon(
                                LiveIcons.headphones,
                                size: 16,
                                color: QC.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'صوت بس',
                                style: QT.plex(
                                  13,
                                  w: FontWeight.w600,
                                  c: QC.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _ctrl(
                        LiveIcons.collapse,
                        'الخروج من الشاشة الكاملة',
                        () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
