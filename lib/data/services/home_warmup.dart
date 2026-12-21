import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_db.dart';

/// Prepares the home during the splash so it opens without a hitch.
///
/// Every icon in the app is an SVG string that flutter_svg parses the first
/// time it's shown. Opening the home parsed ~40 of them at once (plus the
/// day's data from the DB) in the same frame, so the move from the splash
/// stalled. Here the home's SVGs (recorded on an earlier launch, see
/// [QSvg]) are parsed one per frame while the splash plays, straight into
/// flutter_svg's cache, and the day's data is read; the home then finds it
/// all ready.
class HomeWarmup {
  HomeWarmup._();

  static const _key = 'home_warmup_svgs';

  /// The SVGs drawn so far this launch (filled by [QSvg]).
  static final seen = <String>{};

  /// During the splash: prepare what the home will need.
  static Future<void> run() async {
    // Room for all the app's icons, so they aren't parsed again later.
    if (svg.cache.maximumSize < 500) svg.cache.maximumSize = 500;
    DailyDb.forDate(DateTime.now()).ignore(); // opens the DBs early

    List<String> svgs;
    try {
      final p = await SharedPreferences.getInstance();
      svgs = p.getStringList(_key) ?? const [];
    } catch (_) {
      return;
    }
    for (final s in svgs) {
      try {
        await SvgStringLoader(s).loadBytes(null); // same cache key as the icon
      } catch (_) {}
      // One per frame, so the splash's animations keep running smoothly.
      await SchedulerBinding.instance.endOfFrame;
    }
  }

  /// After the home's first frame: remember its SVGs for the next launch.
  static Future<void> save() async {
    final list = seen.toList();
    try {
      final p = await SharedPreferences.getInstance();
      final old = p.getStringList(_key);
      if (old != null &&
          old.length == list.length &&
          old.toSet().containsAll(list)) {
        return; // unchanged
      }
      await p.setStringList(_key, list);
    } catch (_) {}
  }
}
