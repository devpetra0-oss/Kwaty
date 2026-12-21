// كنيستنا ← البث: the church's YouTube live, played right here on the page.
//
// One request, GET /live/current, when the tab is shown (the server checks
// YouTube itself): the live now, else the last live («بث مباشر سابق»),
// and below it the past lives (always, also during a live). Tapping plays the video in the card above,
// no other page. Leaving the tab pauses it.
import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../../data/models/live_stream.dart';
import '../../../data/services/api_service.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../live/live_common.dart' show arNum;
import '../main_shell.dart';

class ChurchLiveSection extends StatefulWidget {
  const ChurchLiveSection({super.key, this.api});

  /// Tests only.
  final ApiService? api;

  @override
  State<ChurchLiveSection> createState() => _ChurchLiveSectionState();
}

class _ChurchLiveSectionState extends State<ChurchLiveSection> {
  late final ApiService _api = widget.api ?? ApiService();

  LiveStatus? _status;
  bool _loading = true;
  bool _failed = false;

  /// A past live the user chose from the list (else: the live, or the last one).
  LiveInfo? _picked;

  YoutubePlayerController? _player;
  String? _playingId;

  final _cardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
    MainShell.tab.addListener(_onTab);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_onTab);
    _player?.close();
    super.dispose();
  }

  /// The tab stays alive: shown again → ask again; hidden → pause the video.
  void _onTab() {
    if (MainShell.tab.value == MainShell.churchTab) {
      _load();
    } else {
      _player?.pauseVideo();
    }
  }

  Future<void> _load() async {
    try {
      final status = await _api.liveStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      // Keep what is on screen; only an empty section shows the error.
      setState(() {
        _loading = false;
        _failed = _status == null;
      });
    }
  }

  /// The video in the big card.
  LiveInfo? get _shown {
    final s = _status;
    if (s == null) return null;
    return _picked ?? s.live ?? (s.past.isEmpty ? null : s.past.first);
  }

  void _play(LiveInfo v) {
    final p = _player;
    if (p == null) {
      _player = YoutubePlayerController.fromVideoId(
        videoId: v.videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          strictRelatedVideos: true,
          interfaceLanguage: 'ar',
        ),
      );
    } else {
      p.loadVideoById(videoId: v.videoId);
    }
    setState(() => _playingId = v.videoId);
  }

  /// From the list: show it in the big card, play it, scroll up to it.
  void _pick(LiveInfo v) {
    setState(() => _picked = v.videoId == _status?.live?.videoId ? null : v);
    _play(v);
    final ctx = _cardKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _skeleton();

    final shown = _shown;
    if (shown == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QSectionTitle('البث المباشر'),
          const SizedBox(height: 12),
          _message(),
        ],
      );
    }

    final live = _status!.live;
    final isLive = live != null && shown.videoId == live.videoId;
    final others = [
      if (live != null && !isLive) live,
      ..._status!.past.where((p) => p.videoId != shown.videoId),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QSectionTitle(
          isLive
              ? 'مباشر دلوقتي'
              : _picked == null
              ? 'آخر بث'
              : 'بث سابق',
        ),
        const SizedBox(height: 12),
        _card(shown, isLive),
        const SizedBox(height: 22),
        const QSectionTitle('تسجيلات سابقة'),
        const SizedBox(height: 12),
        if (others.isEmpty)
          Text(
            'مفيش تسجيلات سابقة لسه',
            textAlign: TextAlign.center,
            style: QT.plex(13, w: FontWeight.w600, c: QC.muted),
          )
        else
          _list(others, live),
      ],
    );
  }

  // ── the big card: poster, or the player once tapped ──
  Widget _card(LiveInfo v, bool isLive) {
    final playing = _playingId == v.videoId && _player != null;
    return QCard(
      key: _cardKey,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
      onTap: playing ? null : () => _play(v),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: playing
                ? YoutubePlayer(
                    controller: _player!,
                    backgroundColor: Colors.black,
                  )
                : AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _Poster(v, live: isLive, playSize: 64),
                  ),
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
                        v.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: QT.kufi(16, w: FontWeight.w800, h: 1.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isLive
                            ? (v.startedAt == null
                                  ? 'مباشر دلوقتي'
                                  : 'بدأ ${_ago(v.startedAt!)}')
                            : v.endedAt == null
                            ? 'بث مباشر سابق'
                            : 'بث مباشر سابق · خلص ${_ago(v.endedAt!)}',
                        style: QT.plex(
                          12.5,
                          w: FontWeight.w600,
                          c: isLive ? QC.red : QC.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!playing) ...[
                  const SizedBox(width: 10),
                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isLive ? QC.red : null,
                      borderRadius: BorderRadius.circular(14),
                      border: isLive
                          ? null
                          : Border.all(color: QC.border, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isLive ? 'شاهد دلوقتي' : 'شاهد التسجيل',
                      style: QT.kufi(13.5, c: isLive ? QC.white : QC.muted),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── تسجيلات سابقة ──
  Widget _list(List<LiveInfo> items, LiveInfo? live) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      children: [
        for (var i = 0; i < items.length; i++)
          QTap(
            radius: 12,
            onTap: () => _pick(items[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: i == items.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: QC.border)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 104,
                      height: 58,
                      child: _Poster(
                        items[i],
                        live: items[i].videoId == live?.videoId,
                        playSize: 30,
                        badge: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: QT.plex(13.5, w: FontWeight.w700, h: 1.45),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[i].videoId == live?.videoId
                              ? 'مباشر دلوقتي'
                              : _when(items[i]),
                          style: QT.plex(
                            12,
                            w: FontWeight.w600,
                            c: items[i].videoId == live?.videoId
                                ? QC.red
                                : QC.muted,
                          ),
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

  Widget _skeleton() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const QSectionTitle('مباشر دلوقتي'),
      const SizedBox(height: 12),
      QShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AspectRatio(aspectRatio: 16 / 9, child: QBone(radius: 18)),
            const SizedBox(height: 14),
            QSkeleton.lines(2, lineHeight: 16, shimmer: false),
          ],
        ),
      ),
    ],
  );

  Widget _message() => QCard(
    radius: 20,
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Text(
          _failed
              ? 'مقدرناش نعرف فيه بث ولا لأ، اتأكد من النت'
              : 'مفيش بث مباشر دلوقتي',
          textAlign: TextAlign.center,
          style: QT.plex(14, w: FontWeight.w600, c: QC.muted),
        ),
        if (_failed) ...[
          const SizedBox(height: 12),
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

/// YouTube thumbnail (in its colours): red «مباشر» for the live, a grey
/// «بث مباشر سابق» badge after.
class _Poster extends StatelessWidget {
  const _Poster(
    this.v, {
    required this.live,
    required this.playSize,
    this.badge = true,
  });

  final LiveInfo v;
  final bool live;
  final double playSize;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.4),
          radius: 1.1,
          colors: [QC.brown, QC.brownDeep, Color(0xFF1E0A05)],
          stops: [0, 0.55, 1],
        ),
      ),
      alignment: Alignment.center,
      child: QCross(size: playSize * 1.4, color: QC.white, opacity: 0.07),
    );
    final url = v.thumbnail;
    final picture = url == null
        ? fallback
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : fallback,
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        if (badge)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 64,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x73000000)],
                ),
              ),
            ),
          ),
        if (badge) Positioned(top: 10, right: 10, child: _Badge(live: live)),
        Center(
          child: Container(
            width: playSize,
            height: playSize,
            decoration: const BoxDecoration(
              color: Color(0x66000000),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.play_arrow_rounded,
              color: QC.white,
              size: playSize * 0.6,
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.live});

  final bool live;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: live ? QC.red : const Color(0xCC5A5A5A),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: live ? QC.white : QC.adapt(const Color(0xFFD0D0D0)),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          live ? 'مباشر' : 'بث مباشر سابق',
          style: QT.plex(12, w: FontWeight.w800, c: QC.white),
        ),
      ],
    ),
  );
}

// ─────────────────────────── Arabic times ───────────────────────────

/// "من ٣ ساعات", "امبارح"… ([t] is UTC from YouTube).
String _ago(DateTime t, [DateTime? now]) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'دلوقتي';
  if (d.inHours < 1) {
    return 'من ${_count(d.inMinutes, 'دقيقة', 'دقيقتين', 'دقايق')}';
  }
  if (d.inDays < 1) return 'من ${_count(d.inHours, 'ساعة', 'ساعتين', 'ساعات')}';
  if (d.inDays == 1) return 'امبارح';
  if (d.inDays < 7) return 'من ${_count(d.inDays, 'يوم', 'يومين', 'أيام')}';
  final l = t.toLocal();
  return 'يوم ${arNum(l.day)} ${_months[l.month - 1]}';
}

/// "الأحد ١٣ ديسمبر · ساعة و٥٠ دقيقة"
String _when(LiveInfo v) {
  final at = (v.startedAt ?? v.endedAt)?.toLocal();
  if (at == null) return 'بث سابق';
  final day =
      '${_days[at.weekday - 1]} ${arNum(at.day)} ${_months[at.month - 1]}';
  final s = v.startedAt, e = v.endedAt;
  if (s == null || e == null || !e.isAfter(s)) return day;
  final m = e.difference(s).inMinutes;
  final h = m ~/ 60, r = m % 60;
  final len = h == 0
      ? _count(r, 'دقيقة', 'دقيقتين', 'دقيقة')
      : [
          _count(h, 'ساعة', 'ساعتين', 'ساعات'),
          if (r > 0) 'و${_count(r, 'دقيقة', 'دقيقتين', 'دقيقة')}',
        ].join(' ');
  return '$day · $len';
}

/// 1 → "ساعة", 2 → "ساعتين", 3–10 → "٣ ساعات", 11+ → "١١ ساعة".
String _count(int n, String one, String two, String few) {
  if (n == 1) return one;
  if (n == 2) return two;
  return n <= 10 ? '${arNum(n)} $few' : '${arNum(n)} $one';
}

const _days = [
  'الاتنين',
  'التلات',
  'الأربع',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
