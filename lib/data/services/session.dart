import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';

/// Logged-in state: API token + user, persisted in SharedPreferences.
/// `name` / `email` keys are kept for screens that read them directly.
class Session {
  Session._();

  static const _kToken = 'api_token';
  static const _kUser = 'api_user';

  static String? token;
  static AppUser? user;

  /// Set by main.dart so a 401 anywhere can send the user back to login.
  static final navigatorKey = GlobalKey<NavigatorState>();

  static bool get isLoggedIn => token != null && token!.isNotEmpty;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString(_kToken);
    final raw = p.getString(_kUser);
    if (raw != null) {
      try {
        user = AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        user = null;
      }
    }
  }

  static Future<void> save(String newToken, AppUser newUser) async {
    token = newToken;
    user = newUser;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kToken, newToken);
    await p.setString(_kUser, jsonEncode(newUser.toJson()));
    await p.setString('name', newUser.name);
    await p.setString('email', newUser.email);
  }

  static Future<void> updateUser(AppUser newUser) async {
    if (token == null) return;
    await save(token!, newUser);
  }

  static Future<void> clear() async {
    token = null;
    user = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
    await p.remove(_kUser);
    await p.remove('name');
    await p.remove('email');
  }

  static bool _redirecting = false;

  /// Token rejected (expired / revoked): wipe it and go to login.
  static Future<void> handleUnauthorized() async {
    if (_redirecting) return;
    _redirecting = true;
    try {
      await clear();
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (_) => false,
      );
    } catch (_) {
      // No UI attached (e.g. background call or tests) — session is cleared.
    } finally {
      _redirecting = false;
    }
  }
}
