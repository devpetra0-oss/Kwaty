// LivePlayer.dc.html — مشغّل البث (كنيستنا ← مباشر)
//
// The church's YouTube live, from GET /live/current (asked when the page
// opens and on pull-to-refresh; the server checks the channel itself).
// Opened from a notification with a videoId, that video plays at once,
// without waiting for the server.
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../../data/models/live_stream.dart';
import '../../../data/services/api_service.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'live_common.dart';

class LivePlayerScreen extends StatefulWidget {
  const LivePlayerScreen({super.key, this.videoId, this.api});

  /// From a notification: play this video right away.
  final String? videoId;

  /// Tests only.
  final ApiService? api;

  /// The church channel's streams (past lives), opened in YouTube.
  static const channelStreams =
      'https://www.youtube.com/@MarGergesChurch/streams';

  @override
  State<LivePlayerScreen> createState() => _LivePlayerScreenState();
}

class _LivePlayerScreenState extends State<LivePlayerScreen> {
  late final ApiService _api = widget.api ?? ApiService();

  YoutubePlayerController? _player;
  String? _videoId; // the video in the player
  LiveInfo? _live; // the server's answer (title of the live)
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final id = widget.videoId;
    if (id != null && id.isNotEmpty) _play(id);
    _load();
  }

  @override
  void dispose() {
    _player?.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final live = await _api.liveCurrent();
      if (!mounted) return;
      setState(() {
        _live = live;
        _loading = false;
      });
      // A new live started (or the first answer): play it. When the live
      // ended, the video in the player stays (YouTube shows its replay).
      if (live != null && live.videoId != _videoId) _play(live.videoId);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'مقدرناش نعرف فيه بث ولا لأ، اتأكد من النت';
        });
      }
    }
  }

  void _play(String videoId) {
    final p = _player;
    if (p == null) {
      _player = YoutubePlayerController.fromVideoId(
        videoId: videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          strictRelatedVideos: true,
          interfaceLanguage: 'ar',
        ),
      );
    } else {
      p.loadVideoById(videoId: videoId);
    }
    setState(() => _videoId = videoId);
  }

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!ok && mounted) qToast(context, 'مقدرناش نفتح يوتيوب');
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(
            title: 'البث المباشر',
            subtitle: 'كنيسة مارجرجس · أسيوط',
          ),
          Expanded(
            child: RefreshIndicator(
              color: QC.brown,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: _body(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body() {
    if (_player != null) return _playing();
    if (_loading) {
      return [
        QShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AspectRatio(aspectRatio: 16 / 9, child: QBone(radius: 18)),
              const SizedBox(height: 16),
              QSkeleton.lines(2, lineHeight: 18, shimmer: false),
            ],
          ),
        ),
      ];
    }
    if (_error != null) return [_message(_error!, retry: true)];
    return [_noLive()];
  }

  List<Widget> _playing() {
    final live = _live;
    // The server's title only when it is about the video that plays.
    final title = live != null && live.videoId == _videoId
        ? live.title
        : 'بث مباشر';
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: YoutubePlayer(
          controller: _player!,
          backgroundColor: Colors.black,
        ),
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(title, style: QT.kufi(18, w: FontWeight.w800, h: 1.5)),
          ),
          if (live != null && live.videoId == _videoId) ...[
            const SizedBox(width: 10),
            const Padding(padding: EdgeInsets.only(top: 4), child: LiveBadge()),
          ],
        ],
      ),
      const SizedBox(height: 2),
      Text('مباشر من كنيسة مارجرجس بأسيوط', style: QT.plex(13, c: QC.muted)),
      const SizedBox(height: 14),
      Row(
        children: [
          LiveActionTile(
            icon: QI.share,
            label: 'مشاركة',
            onTap: () => SharePlus.instance.share(
              ShareParams(
                text:
                    'تابع البث المباشر من كنيسة مارجرجس بأسيوط\n'
                    'https://www.youtube.com/watch?v=$_videoId',
              ),
            ),
          ),
          const SizedBox(width: 8),
          LiveActionTile(
            icon: LiveIcons.expand,
            label: 'في يوتيوب',
            onTap: () => _openUrl('https://www.youtube.com/watch?v=$_videoId'),
          ),
          const SizedBox(width: 8),
          LiveActionTile(
            icon: LiveIcons.repeat,
            label: 'البثوث السابقة',
            onTap: () => _openUrl(LivePlayerScreen.channelStreams),
          ),
        ],
      ),
    ];
  }

  Widget _noLive() => QCard(
    radius: 24,
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: QC.tan, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: QIcon(QI.church, size: 32, color: QC.brown),
        ),
        const SizedBox(height: 16),
        Text(
          'لا يوجد بث مباشر الآن',
          textAlign: TextAlign.center,
          style: QT.kufi(18, w: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'هيوصلك إشعار أول ما البث يبدأ',
          textAlign: TextAlign.center,
          style: QT.plex(14, c: QC.muted),
        ),
        const SizedBox(height: 18),
        QButton.outline(
          label: 'البثوث السابقة',
          height: 46,
          onTap: () => _openUrl(LivePlayerScreen.channelStreams),
        ),
      ],
    ),
  );

  Widget _message(String text, {bool retry = false}) => Padding(
    padding: const EdgeInsets.only(top: 40),
    child: Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: QT.plex(15, w: FontWeight.w600, c: QC.muted),
        ),
        if (retry) ...[
          const SizedBox(height: 14),
          QButton.outline(
            label: 'حاول تاني',
            height: 44,
            onTap: () {
              setState(() => _loading = true);
              _load();
            },
          ),
        ],
      ],
    ),
  );
}
