import 'package:flutter/foundation.dart';

/// What the server says about updating this copy of the app
/// (`update` in GET /app/config).
@immutable
class AppUpdate {
  /// `none` | `optional` | `required`.
  final String status;
  final String? latestVersion;
  final String? minVersion;
  final String? storeUrl;
  final String? message;

  const AppUpdate({
    required this.status,
    this.latestVersion,
    this.minVersion,
    this.storeUrl,
    this.message,
  });

  bool get required => status == 'required';
  bool get optional => status == 'optional';

  static AppUpdate? fromJson(Object? j) {
    if (j is! Map) return null;
    String? s(String k) {
      final v = j[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    final status = s('status');
    if (status != 'none' && status != 'optional' && status != 'required') {
      return null;
    }
    return AppUpdate(
      status: status!,
      latestVersion: s('latest_version'),
      minVersion: s('min_version'),
      storeUrl: s('store_url'),
      message: s('message'),
    );
  }

  Map<String, Object?> toJson() => {
    'status': status,
    'latest_version': latestVersion,
    'min_version': minVersion,
    'store_url': storeUrl,
    'message': message,
  };

  /// Compares "1.2.10" with "1.2.9" number by number (like PHP's
  /// version_compare for plain numbers). Missing parts count as 0.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => [
      for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
    ];
    final x = parts(a), y = parts(b);
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d.sign;
    }
    return 0;
  }
}
