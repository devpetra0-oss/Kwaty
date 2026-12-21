import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/reading_font.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('reading size: medium by default, saved, reloaded, clamped', () async {
    SharedPreferences.setMockInitialValues({});
    await ReadingFont.load();
    expect(ReadingFont.level.value, ReadingFont.medium);

    ReadingFont.set(4);
    await Future<void>.delayed(Duration.zero);
    final p = await SharedPreferences.getInstance();
    expect(p.getInt('settings.font_level'), 4); // Settings' key

    ReadingFont.level.value = 0; // as on a new launch…
    await ReadingFont.load(); // …it comes back
    expect(ReadingFont.level.value, 4);

    ReadingFont.set(9);
    expect(ReadingFont.level.value, ReadingFont.count - 1);
    ReadingFont.set(ReadingFont.medium); // leave it as found
  });
}
