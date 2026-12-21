import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// The server's app config (GET /app/config). For now only the feast
/// themes are used: the splash takes the look of the active feast.
///
/// The splash never waits for the server: it opens with the feast saved
/// on this phone, and asks the server in the background. If the answer
/// differs from what's saved, the new one is saved and shows from the
/// next launch.
class AppConfig {
  AppConfig._();

  static const _kFeast = 'app_feast';

  /// Feasts the app has a look for. Other active keys are ignored until
  /// their designs are added.
  static const supportedFeasts = {'christmas'};

  /// The feast whose theme is on for this launch (e.g. 'christmas'), or null.
  static String? activeFeast;

  /// For tests: replaces the network call.
  static Future<Map<String, dynamic>> Function()? fetchOverride;

  /// The background refresh started by the last [load] (for tests).
  static Future<void>? refreshing;

  /// Reads the saved feast (fast, local only) and starts the refresh.
  static Future<void> load() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      activeFeast = prefs.getString(_kFeast);
      if (!supportedFeasts.contains(activeFeast)) activeFeast = null;
    } catch (_) {
      activeFeast = null;
    }
    if (prefs != null) refreshing = _refresh(prefs);
  }

  /// Asks the server; saves its feast for next launch if it changed.
  /// Offline / server error: keeps what's saved.
  static Future<void> _refresh(SharedPreferences prefs) async {
    try {
      final body = await (fetchOverride ?? ApiService().appConfig)();
      final data = body['data'];
      if (data is! Map<String, dynamic>) return;
      final feast = feastFrom(data);
      if (feast == prefs.getString(_kFeast)) return; // unchanged
      if (feast == null) {
        await prefs.remove(_kFeast);
      } else {
        await prefs.setString(_kFeast, feast);
      }
    } catch (_) {}
  }

  /// The first feast that is listed in `active_keys`, enabled in `themes`,
  /// and has a look in the app — while `feast_themes.enabled` is true.
  static String? feastFrom(Map<String, dynamic>? data) {
    final f = data?['feast_themes'];
    if (f is! Map || f['enabled'] != true) return null;
    final enabled = <String>{
      for (final t in (f['themes'] as List? ?? const []))
        if (t is Map && t['enabled'] == true && t['key'] is String)
          t['key'] as String,
    };
    for (final k in (f['active_keys'] as List? ?? const [])) {
      if (enabled.contains(k) && supportedFeasts.contains(k)) {
        return k as String;
      }
    }
    return null;
  }
}
