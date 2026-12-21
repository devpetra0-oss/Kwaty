import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../../firebase_options.dart';
import '../../navigation/app_router.dart';
import '../../presentation/design/q_kit.dart';
import 'api_service.dart';
import 'session.dart';

/// Push notifications (Firebase Cloud Messaging).
///
/// Every phone subscribes to the topic `live`: the server sends one message
/// there when the church's YouTube live starts:
///   notification {title «🔴 بث مباشر الآن», body: video title}
///   data {type: live, videoId}
/// Tapping it opens «مباشر» on that video. Other message types are ignored
/// here, so new kinds can be added later without breaking this.
///
/// Firebase settings: lib/firebase_options.dart (`flutterfire configure`).
/// If Firebase can't start, [start] logs and returns: the app works, just
/// without notifications.
class PushService {
  PushService._();

  static const liveTopic = 'live';

  /// For the in-app banner when a live starts while the app is open.
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  static bool _started = false;

  /// Firebase started: [currentToken] can ask for the token.
  static bool _ready = false;

  /// The main page is up: a tapped notification can open a page now.
  /// Before that (splash, login) the video waits in [_pending].
  static bool _homeReady = false;
  static String? _pending;
  static String? _pendingRoute;

  /// Called after runApp (never awaited by the UI).
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      debugPrint('Push: Firebase is not configured ($e)');
      return;
    }
    _ready = true;
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
    final fm = FirebaseMessaging.instance;

    // Tapped while the app was in the background.
    FirebaseMessaging.onMessageOpenedApp.listen(_opened);
    // Arrived while the app is open: Android shows nothing by itself.
    FirebaseMessaging.onMessage.listen(_foreground);

    try {
      // Tapped while the app was closed: it started because of it.
      final first = await fm.getInitialMessage();
      if (first != null) _opened(first);

      await fm.requestPermission(); // iOS + Android 13+
      await fm.subscribeToTopic(liveTopic);

      // The server's other notifications (answers, meetings) need the token.
      final token = await fm.getToken();
      if (token != null) unawaited(_sendToken(token));
      fm.onTokenRefresh.listen(_sendToken);
    } catch (e) {
      debugPrint('Push: setup failed ($e)'); // offline, no Play services…
    }
  }

  /// This phone's FCM token, sent with login / register so the server can
  /// reach the account at once (the token sent on start needs a session).
  /// Null when Firebase is not up or the token is slow: the login goes on.
  static Future<String?> currentToken() async {
    if (!_ready) return null;
    try {
      return await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 3),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _sendToken(String token) async {
    if (!Session.isLoggedIn) return;
    try {
      await ApiService().updateDeviceToken(token);
    } catch (_) {} // sent again on the next start
  }

  /// `videoId` of a «live» message, or null for any other message.
  static String? liveVideoOf(RemoteMessage m) {
    if (m.data['type'] != 'live') return null;
    final id = m.data['videoId'];
    return id is String && id.isNotEmpty ? id : null;
  }

  static void _opened(RemoteMessage m) {
    final id = liveVideoOf(m);
    if (id != null) openLive(id);
  }

  static void _foreground(RemoteMessage m) {
    final id = liveVideoOf(m);
    if (id == null) return;
    final title = m.notification?.body ?? '';
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: QC.text,
          duration: const Duration(seconds: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            title.isEmpty ? '🔴 بث مباشر الآن' : '🔴 بث مباشر الآن · $title',
            style: QT.plex(14, c: QC.white),
          ),
          action: SnackBarAction(
            label: 'شاهد',
            textColor: QC.gold,
            onPressed: () => openLive(id),
          ),
        ),
      );
  }

  /// Opens «مباشر» on [videoId]: now, or once the main page is shown.
  static void openLive(String videoId) {
    if (!_homeReady) {
      _pending = videoId;
      return;
    }
    Session.navigatorKey.currentState?.pushNamed(
      Routes.livePlayer,
      arguments: {'videoId': videoId},
    );
  }

  /// Opens [route] (e.g. a tapped daily reminder): now, or once the main
  /// page is shown.
  static void openPage(String route) {
    if (!_homeReady) {
      _pendingRoute = route;
      return;
    }
    Session.navigatorKey.currentState?.pushNamed(route);
  }

  /// The main page is shown (MainShell): open a notification tapped earlier.
  static void homeShown() {
    _homeReady = true;
    final id = _pending;
    final route = _pendingRoute;
    _pending = _pendingRoute = null;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => openLive(id));
    } else if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => openPage(route));
    }
  }

  static void homeGone() => _homeReady = false;
}

/// Messages that arrive while the app is in the background or closed. The
/// system shows the notification itself; nothing else to do for now.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {}
