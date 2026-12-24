import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/presentation/screens/login/login_screen.dart';

void main() {
  testWidgets('login shows «كمّل بحساب جوجل»; Apple only on the iPhone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('أو بالإيميل'), findsOneWidget);
    expect(find.text('كمّل بحساب جوجل'), findsOneWidget);
    // Tests run on the desktop, not iOS.
    expect(find.text('كمّل بحساب أبل'), findsNothing);
    // Opens on login, with the email form under the buttons.
    expect(find.text('دخول'), findsOneWidget);
    expect(find.text('ابدأ رحلتك'), findsNothing);
  });
}
