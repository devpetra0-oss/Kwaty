import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Logs every API request/response to the debug console.
///
/// - On by default in debug/profile builds, always off in release.
/// - Force it on or off: `--dart-define=API_LOG=true|false`.
/// - Passwords and tokens are masked; long bodies are truncated.
///
/// Filter the console by `[API]`.
class ApiLog {
  ApiLog._();

  static const _flag = String.fromEnvironment('API_LOG');
  static bool enabled = _flag.isEmpty ? !kReleaseMode : _flag == 'true';

  static const _maxBody = 2000;
  static const _secretKeys = {
    'password',
    'password_confirmation',
    'token',
    'device_token',
  };
  static int _seq = 0;

  static int request(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body,
  ) {
    final id = ++_seq;
    if (!enabled) return id;
    final auth = headers['Authorization'];
    _out([
      '→ #$id $method $uri',
      if (auth != null) '  Authorization: ${_maskToken(auth)}',
      if (body != null) '  body: ${_trim(_pretty(_mask(body)))}',
    ]);
    return id;
  }

  static void response(
    int id,
    String method,
    Uri uri,
    http.Response res,
    Duration took,
  ) {
    if (!enabled) return;
    String body;
    try {
      body = _pretty(_mask(jsonDecode(utf8.decode(res.bodyBytes))));
    } catch (_) {
      body = utf8.decode(res.bodyBytes, allowMalformed: true);
    }
    final ok = res.statusCode >= 200 && res.statusCode < 300;
    _out([
      '${ok ? '←' : '✗'} #$id ${res.statusCode} $method ${uri.path} (${took.inMilliseconds}ms)',
      if (body.isNotEmpty) '  ${_trim(body)}',
    ]);
  }

  static void failure(
    int id,
    String method,
    Uri uri,
    Duration took,
    Object error,
  ) {
    if (!enabled) return;
    _out(['✗ #$id $method $uri (${took.inMilliseconds}ms) — $error']);
  }

  /// Success line for non-JSON responses (e.g. a file download).
  static void done(int id, String method, Uri uri, Duration took, String info) {
    if (!enabled) return;
    _out(['← #$id $method ${uri.path} (${took.inMilliseconds}ms) — $info']);
  }

  static void _out(List<String> lines) {
    final msg = lines.join('\n');
    // debugPrint → `flutter run` console / logcat; developer.log → DevTools Logging.
    debugPrint('[API] $msg');
    developer.log(msg, name: 'API');
  }

  static Object? _mask(Object? v) {
    if (v is Map) {
      return {
        for (final e in v.entries)
          e.key: _secretKeys.contains(e.key) && e.value is String
              ? (e.key == 'token' ? _maskToken(e.value as String) : '••••')
              : _mask(e.value),
      };
    }
    if (v is List) return v.map(_mask).toList();
    return v;
  }

  static String _maskToken(String t) {
    final bearer = t.startsWith('Bearer ');
    final raw = bearer ? t.substring(7) : t;
    final shown = raw.length <= 8 ? '••••' : '${raw.substring(0, 6)}…';
    return bearer ? 'Bearer $shown' : shown;
  }

  static String _pretty(Object? v) =>
      const JsonEncoder.withIndent('  ').convert(v).replaceAll('\n', '\n  ');

  static String _trim(String s) => s.length <= _maxBody
      ? s
      : '${s.substring(0, _maxBody)}… (+${s.length - _maxBody} chars)';
}
