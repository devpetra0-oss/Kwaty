import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme/app_theme.dart';
import 'navigation/app_router.dart';
import 'data/services/app_appearance.dart';
import 'data/services/bible_audio.dart';
import 'data/services/daily_reminder.dart';
import 'data/services/daily_updater.dart';
import 'data/services/meeting_live.dart';
import 'data/services/push_service.dart';
// import 'data/services/reading_schedule_reminder.dart'; // جدول قرايتي
import 'data/services/reading_font.dart';
import 'data/services/session.dart';
import 'presentation/widgets/update_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ChapterPlayer.init();
  await ReadingFont.load(); // the reading text size (Settings / pages)
  await AppAppearance.load(); // فاتح · غامق · تلقائي (Settings)
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const QuwwatiApp());
  // Newer daily content from the server, if any (quiet; offline is fine).
  DailyUpdater.start();
  // Meeting changes made offline reach the server when it's back.
  MeetingLive.start();
  // Notifications (topic «live»): after the first frame, never blocking it.
  unawaited(PushService.start());
  // «التذكير اليومي»: the next days' verses, at the time chosen in Settings.
  unawaited(DailyReminder.sync());
  // «جدول قرايتي»: a reminder on days whose portion isn't read yet.
  // مستخبي لحد النسخة الجاية. شيل الكومنت يرجع (ومعاه الـ import).
  // ReadingScheduleReminder.start();
}

class QuwwatiApp extends StatelessWidget {
  const QuwwatiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppAppearance.mode,
      builder: (context, _, _) => _app(),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'قُوَّتِي',
      navigatorKey: Session.navigatorKey,
      scaffoldMessengerKey: PushService.messengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: AppAppearance.themeMode,
      locale: const Locale('ar'),
      onGenerateRoute: AppRouter.generateRoute,
      initialRoute: '/',
      builder: (context, child) {
        final brightness = Theme.of(context).brightness;
        AppAppearance.apply(context, brightness);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: UpdateGate(child: child!),
          ),
        );
      },
    );
  }
}
