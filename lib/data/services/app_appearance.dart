import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/design/q_kit.dart';

/// «المظهر» (Settings): فاتح · غامق · تلقائي (follows the phone).
///
/// The screens paint with QC colors, which follow [QC.dark]. The app root
/// sets it from the resolved theme and rebuilds every widget when it flips.
class AppAppearance {
  AppAppearance._();

  static const key = 'settings.theme'; // 0 فاتح · 1 غامق · 2 تلقائي
  static const light = 0, dark = 1, system = 2;

  static final mode = ValueNotifier<int>(light);

  static ThemeMode get themeMode => switch (mode.value) {
    dark => ThemeMode.dark,
    system => ThemeMode.system,
    _ => ThemeMode.light,
  };

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getInt(key) ?? light;
      mode.value = (v >= light && v <= system) ? v : light;
    } catch (_) {}
  }

  static Future<void> set(int v) async {
    mode.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(key, v);
    } catch (_) {}
  }

  /// Called by the app root with the brightness it resolved. When dark mode
  /// flips, every widget is rebuilt so it reads the new QC colors (also the
  /// pages kept alive in the tabs and under the current route).
  static void apply(BuildContext context, Brightness b) {
    final dark = b == Brightness.dark;
    if (QC.dark == dark) return;
    QC.dark = dark;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
    });
  }
}
