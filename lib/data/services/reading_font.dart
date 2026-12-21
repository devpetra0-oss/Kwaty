import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The one text size of the reading screens (Bible, Agpeya, prayers,
/// hymns, daily content, church books): 5 levels, 0 = smallest,
/// 2 = medium (the default). Set from Settings or from the magnifier
/// buttons inside any page, and remembered across launches.
class ReadingFont {
  ReadingFont._();

  /// Same key the Settings slider always used.
  static const _key = 'settings.font_level';
  static const count = 5;
  static const medium = 2;

  /// Screens listen to this and rebuild when the size changes.
  static final level = ValueNotifier<int>(medium);

  /// Text size relative to medium, for screens with their own base sizes.
  static const _factors = [14 / 17, 15 / 17, 1.0, 20 / 17, 23 / 17];
  static double get factor => _factors[level.value];

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      level.value = (p.getInt(_key) ?? medium).clamp(0, count - 1);
    } catch (_) {}
  }

  static void set(int l) {
    final v = l.clamp(0, count - 1);
    if (v == level.value) return;
    level.value = v;
    SharedPreferences.getInstance()
        .then((p) => p.setInt(_key, v))
        .catchError((_) => false);
  }
}

/// Rebuilds the screen when the reading text size changes (from Settings
/// or another page).
mixin ReadingFontListener<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    ReadingFont.level.addListener(_onReadingFont);
  }

  void _onReadingFont() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ReadingFont.level.removeListener(_onReadingFont);
    super.dispose();
  }
}
