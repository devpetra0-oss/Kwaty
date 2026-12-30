import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'app_update.dart';

/// The server's app config (GET /app/config): the feast theme (the splash
/// takes its look) and the app update («تحديث إجباري / اختياري»).
///
/// The splash never waits for the server: it opens with the feast saved
/// on this phone, and asks the server in the background. If the answer
/// differs from what's saved, the new one is saved and shows from the
/// next launch.
class AppConfig {
  AppConfig._();

  static const _kFeast = 'app_feast';
  static const _kRequired = 'app_update_required';
  static const _kSkipped = 'app_update_skipped';

  /// The update the server asked for, shown by UpdateGate. A required one
  /// is saved, so the next launch blocks at once, even offline.
  static final update = ValueNotifier<AppUpdate?>(null);

  /// This app's version ("1.0.0") and platform ('android' / 'ios').
  static String? version;
  static String? platform;

  /// For tests: replaces the version read from the phone.
  static String? versionOverride;
  static String? platformOverride;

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
    platform =
        platformOverride ??
        (kIsWeb
            ? null
            : switch (defaultTargetPlatform) {
                TargetPlatform.android => 'android',
                TargetPlatform.iOS => 'ios',
                _ => null,
              });
    try {
      version = versionOverride ?? (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      version = null;
    }
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      activeFeast = prefs.getString(_kFeast);
      if (!supportedFeasts.contains(activeFeast)) activeFeast = null;
      _restoreRequired(prefs);
    } catch (_) {
      activeFeast = null;
    }
    if (prefs != null) refreshing = _refresh(prefs);
  }

  /// A required update saved last time still blocks while this version is
  /// below its minimum.
  static void _restoreRequired(SharedPreferences prefs) {
    final raw = prefs.getString(_kRequired);
    if (raw == null) return;
    try {
      final u = AppUpdate.fromJson(jsonDecode(raw));
      final v = version, min = u?.minVersion;
      if (u != null &&
          v != null &&
          min != null &&
          AppUpdate.compareVersions(v, min) < 0) {
        update.value = u;
      }
    } catch (_) {}
  }

  /// The update to show for [u]: a skipped optional one stays hidden until
  /// a newer version comes out.
  static AppUpdate? _visible(AppUpdate? u, SharedPreferences prefs) {
    if (u == null || u.status == 'none') return null;
    if (u.optional && u.latestVersion == prefs.getString(_kSkipped)) {
      return null;
    }
    return u;
  }

  /// «بعدين»: hides this optional version.
  static Future<void> skipOptional() async {
    final u = update.value;
    if (u == null || !u.optional) return;
    update.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSkipped, u.latestVersion ?? '');
    } catch (_) {}
  }

  static Future<void> _applyUpdate(
    Map<String, dynamic> data,
    SharedPreferences prefs,
  ) async {
    if (!data.containsKey('update')) return;
    final u = AppUpdate.fromJson(data['update']);
    if (u != null && u.required) {
      await prefs.setString(_kRequired, jsonEncode(u.toJson()));
    } else {
      await prefs.remove(_kRequired);
    }
    update.value = _visible(u, prefs);
  }

  /// Asks the server; saves its feast for next launch if it changed.
  /// Offline / server error: keeps what's saved.
  static Future<void> _refresh(SharedPreferences prefs) async {
    try {
      final body =
          await (fetchOverride ??
              () => ApiService().appConfig(
                platform: platform,
                version: version,
              ))();
      final data = body['data'];
      if (data is! Map<String, dynamic>) return;
      await _applyUpdate(data, prefs);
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
