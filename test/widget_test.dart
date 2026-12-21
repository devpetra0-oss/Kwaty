import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/app_config.dart';
import 'package:quwwati/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('App launches and leaves the splash', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    AppConfig.fetchOverride = () async => {}; // no server: usual look
    await tester.pumpWidget(const QuwwatiApp());
    // Splash: loads its animations, plays the logo (4 s at 60 fps) + hold
    // (1.4 s) + fade, then /login (no saved token). Real async work (assets,
    // prefs) runs in between.
    for (var i = 0; i < 600; i++) {
      if (i % 10 == 0) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(find.text('أهلاً بيك في قوتي'), findsOneWidget);
  });
}
