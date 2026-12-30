import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../navigation/app_router.dart';
import 'daily_reminder.dart';
import 'reading_db.dart';
import 'reading_schedule.dart';

/// «جدول قرايتي» reminder: at the chosen time, on each day whose portion
/// isn't finished yet — so it comes when someone didn't read, or didn't
/// open the app at all that day.
///
/// The next [days] days are scheduled one by one, and scheduled again when
/// the app starts, the schedule changes or a chapter is marked read (which
/// drops today's reminder once today's portion is done). Offline.
class ReadingScheduleReminder {
  ReadingScheduleReminder._();

  static const days = 14;
  static const firstId = 7100; // 7100..7113 (the daily verse uses 7000..)

  static const _channel = AndroidNotificationDetails(
    'reading_schedule',
    'جدول قرايتي',
    channelDescription: 'تذكير بنصيب اليوم لو لسه ماقريتوش',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_quwwati',
  );

  static bool _started = false;
  static Timer? _debounce;

  /// From main(): schedules now and again whenever reading changes.
  static void start() {
    if (_started) return;
    _started = true;
    void later() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () => unawaited(sync()));
    }

    ReadingDb.changes.addListener(later);
    ReadingSchedules.changes.addListener(later);
    unawaited(sync());
  }

  /// What each scheduled notification says, for the next [days] days from
  /// [now] → (day offset from today, title, body). Today is left out when
  /// its portion is done or the time has passed; days past the end too.
  @visibleForTesting
  static List<(int, String, String)> plan(
    ReadingSchedule s,
    Set<int> read,
    DateTime now,
  ) {
    final out = <(int, String, String)>[];
    final today = DateTime(now.year, now.month, now.day);
    final behind = s.behind(read, today);
    for (var i = 0; i < days; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final day = s.indexOf(date);
      if (day < 0 || day >= s.dayCount) continue;
      if (s.isDone(day, read)) continue;
      if (i == 0 && now.hour * 60 + now.minute >= s.reminderMinutes) {
        continue;
      }
      final portion = ReadingSchedule.label(s.days[day]);
      // Days already missed by today stay missed on the days after.
      final late = behind + (i == 0 ? 0 : i);
      out.add((
        i,
        late > 0 ? '📖 قرايتك مستنياك' : '📖 نصيب النهارده',
        late > 0
            ? 'لسه ماقريتش $portion — دقايق وتخلّصه'
            : 'نصيب النهارده: $portion',
      ));
    }
    return out;
  }

  /// Cancels and schedules again from the saved schedule. Never throws.
  static Future<void> sync() async {
    if (kIsWeb) return;
    if (!await DailyReminder.ready()) return;
    final plugin = DailyReminder.plugin;
    try {
      for (var i = 0; i < days; i++) {
        await plugin.cancel(id: firstId + i);
      }
      final s = await ReadingSchedules.current();
      if (s == null || !s.reminderOn) return;
      final read = await ReadingSchedules.readFor(s);
      final now = tz.TZDateTime.now(tz.local);
      for (final (i, title, body) in plan(s, read, now)) {
        final at = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day + i,
          s.reminderMinutes ~/ 60,
          s.reminderMinutes % 60,
        );
        await plugin.zonedSchedule(
          id: firstId + i,
          scheduledDate: at,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.channelId,
              _channel.channelName,
              channelDescription: _channel.channelDescription,
              importance: _channel.importance,
              priority: _channel.priority,
              icon: _channel.icon,
              styleInformation: BigTextStyleInformation(body),
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: Routes.readingSchedule,
        );
      }
    } catch (e) {
      debugPrint('ReadingScheduleReminder: scheduling failed ($e)');
    }
  }
}
