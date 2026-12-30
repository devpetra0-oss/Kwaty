import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../navigation/app_router.dart';
import 'content_db.dart';
import 'push_service.dart';

/// «التذكير اليومي» (Settings): a local notification every day at the chosen
/// time, with that day's verse («آية اليوم») from the offline daily content.
///
/// Each day has its own text, so the next [days] days are scheduled one by
/// one (not one repeating notification), and scheduled again whenever the
/// app starts or the setting changes. No server, works offline.
class DailyReminder {
  DailyReminder._();

  static const kEnabled = 'settings.daily_reminder';
  static const kMinutes = 'settings.reminder_minutes';
  static const defaultEnabled = true;
  static const defaultMinutes = 8 * 60; // ٨:٠٠ ص

  /// How many days ahead are scheduled (the app is usually opened before).
  static const days = 14;
  static const _firstId =
      7000; // ids 7000..7013, apart from other notifications

  static const _channel = AndroidNotificationDetails(
    'daily_reminder',
    'التذكير اليومي',
    channelDescription: 'آية اليوم كل يوم في الوقت اللي تختاره',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_quwwati',
    styleInformation: BigTextStyleInformation(''),
  );

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _init;

  static Future<bool> _ready() => _init ??= _initialize();

  /// The local notifications, set up once (time zone + tap handling) and
  /// shared with [ReadingScheduleReminder]. A tap opens the page in the
  /// notification's payload.
  static FlutterLocalNotificationsPlugin get plugin => _plugin;
  static Future<bool> ready() => _ready();

  static Future<bool> _initialize() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_quwwati'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) =>
            PushService.openPage(_route(r.payload)),
      );
      // Started by tapping a reminder while the app was closed.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true &&
          launch?.notificationResponse != null) {
        PushService.openPage(_route(launch!.notificationResponse!.payload));
      }
      return true;
    } catch (e) {
      debugPrint('DailyReminder: setup failed ($e)');
      return false;
    }
  }

  static String _route(String? payload) =>
      (payload != null && payload.startsWith('/')) ? payload : Routes.verse;

  /// Schedules (or cancels) the reminders from the saved settings. Called on
  /// app start and from Settings; never throws.
  static Future<void> sync() async {
    if (kIsWeb) return;
    if (!await _ready()) return;
    try {
      final p = await SharedPreferences.getInstance();
      final on = p.getBool(kEnabled) ?? defaultEnabled;
      final minutes = p.getInt(kMinutes) ?? defaultMinutes;

      for (var i = 0; i < days; i++) {
        await _plugin.cancel(id: _firstId + i);
      }
      if (!on) return;

      await _askPermission();
      final now = tz.TZDateTime.now(tz.local);
      var first = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        minutes ~/ 60,
        minutes % 60,
      );
      if (!first.isAfter(now)) first = first.add(const Duration(days: 1));

      for (var i = 0; i < days; i++) {
        final at = tz.TZDateTime(
          tz.local,
          first.year,
          first.month,
          first.day + i,
          first.hour,
          first.minute,
        );
        final (title, body) = await textFor(
          DateTime(at.year, at.month, at.day),
        );
        await _plugin.zonedSchedule(
          id: _firstId + i,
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
          // Inexact: no «alarms» permission needed; it may come a few minutes late.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: Routes.verse,
        );
      }
    } catch (e) {
      debugPrint('DailyReminder: scheduling failed ($e)');
    }
  }

  /// The notification for [day]: its verse, or a general line when that day
  /// has none.
  @visibleForTesting
  static Future<(String, String)> textFor(DateTime day) async {
    const title = '✝ آية اليوم';
    try {
      final c = await DailyDb.forDate(
        day,
        has: (c) => (c.verse ?? '').trim().isNotEmpty,
      );
      final verse = (c?.verse ?? '').trim();
      if (verse.isNotEmpty) {
        final ref = (c?.verseRef ?? '').trim();
        return (title, ref.isEmpty ? '«$verse»' : '«$verse» ($ref)');
      }
    } catch (_) {}
    return (title, 'رسالتك اليومية مستنياك في قوتي');
  }

  static Future<void> askPermission() => _askPermission();

  static Future<void> _askPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true);
    } catch (_) {}
  }
}
