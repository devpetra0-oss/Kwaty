import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «رحلتك النهاردة» on the home: which of today's steps were done.
/// A step counts as done once its page is opened for today; it starts
/// over every day.
class DailyJourney {
  DailyJourney._();

  /// The steps, in order (their routes).
  static const steps = ['/daily/new-day', '/daily/training', '/daily/prayer'];

  static const _kDay = 'journey.day';
  static const _kDone = 'journey.done';

  /// Today's done steps (routes). The home listens to it.
  static final done = ValueNotifier<Set<String>>({});

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  /// Reads today's progress (a new day starts empty).
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      done.value = p.getString(_kDay) == _today()
          ? (p.getStringList(_kDone) ?? const []).toSet()
          : <String>{};
    } catch (_) {}
  }

  /// Marks [route] done for today (ignored if it isn't a journey step).
  static Future<void> mark(String? route) async {
    if (route == null || !steps.contains(route)) return;
    await load(); // the day may have changed since
    if (done.value.contains(route)) return;
    done.value = {...done.value, route};
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kDay, _today());
      await p.setStringList(_kDone, done.value.toList());
    } catch (_) {}
  }
}
