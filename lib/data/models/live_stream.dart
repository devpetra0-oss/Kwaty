/// A church YouTube live (GET /live/current): the one on now (`live`) or one
/// that ended (`past`, with [endedAt]). Times are UTC from YouTube.
class LiveInfo {
  final String videoId;
  final String title;
  final String? thumbnail;
  final DateTime? startedAt;
  final DateTime? endedAt;

  const LiveInfo({
    required this.videoId,
    required this.title,
    this.thumbnail,
    this.startedAt,
    this.endedAt,
  });

  factory LiveInfo.fromJson(Map<String, dynamic> json) => LiveInfo(
    videoId: json['videoId'] as String,
    title: (json['title'] as String?) ?? '',
    thumbnail: json['thumbnail'] as String?,
    startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
    endedAt: DateTime.tryParse(json['endedAt'] as String? ?? ''),
  );

  /// Ended: a replay, not live any more.
  bool get ended => endedAt != null;

  /// Watch page on YouTube (share / open in the YouTube app).
  String get url => 'https://www.youtube.com/watch?v=$videoId';
}

/// GET /live/current: the live now (or null) and the latest lives that ended,
/// newest first.
class LiveStatus {
  final LiveInfo? live;
  final List<LiveInfo> past;

  const LiveStatus({this.live, this.past = const []});

  factory LiveStatus.fromJson(Map<String, dynamic> json) {
    final live = json['live'];
    final past = json['past'];
    return LiveStatus(
      live: live is Map<String, dynamic> ? LiveInfo.fromJson(live) : null,
      past: [
        if (past is List)
          for (final p in past)
            if (p is Map<String, dynamic>) LiveInfo.fromJson(p),
      ],
    );
  }
}

class LiveStream {
  final String url;
  final bool isLive;
  final String? title;
  final int? viewerCount;

  const LiveStream({
    required this.url,
    required this.isLive,
    this.title,
    this.viewerCount,
  });

  factory LiveStream.fromJson(Map<String, dynamic> json) {
    return LiveStream(
      url: json['url'] as String,
      isLive: json['is_live'] as bool,
      title: json['title'] as String?,
      viewerCount: json['viewer_count'] as int?,
    );
  }
}

class LiveScheduleItem {
  final int id;
  final String title;
  final String day;
  final String time;
  final String? thumbnailUrl;

  const LiveScheduleItem({
    required this.id,
    required this.title,
    required this.day,
    required this.time,
    this.thumbnailUrl,
  });

  factory LiveScheduleItem.fromJson(Map<String, dynamic> json) {
    return LiveScheduleItem(
      id: json['id'] as int,
      title: json['title'] as String,
      day: json['day'] as String,
      time: json['time'] as String,
      thumbnailUrl: json['thumbnail_url'] as String?,
    );
  }
}

class Recording {
  final int id;
  final String title;
  final String url;
  final String? thumbnailUrl;
  final String? duration;
  final DateTime? date;

  const Recording({
    required this.id,
    required this.title,
    required this.url,
    this.thumbnailUrl,
    this.duration,
    this.date,
  });

  factory Recording.fromJson(Map<String, dynamic> json) {
    return Recording(
      id: json['id'] as int,
      title: json['title'] as String,
      url: json['url'] as String,
      thumbnailUrl: json['thumbnail_url'] as String?,
      duration: json['duration'] as String?,
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : null,
    );
  }
}
