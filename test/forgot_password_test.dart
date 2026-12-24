import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/presentation/screens/login/login_screen.dart';

void main() {
  testWidgets('«نسيت الباسورد؟» opens the code screen and checks the email', (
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

    // Only in login mode (the first one), not when making a new account.
    expect(find.text('نسيت الباسورد؟'), findsOneWidget);
    await tester.ensureVisible(find.text('اعمل حساب جديد'));
    await tester.tap(find.text('اعمل حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('نسيت الباسورد؟'), findsNothing);
    await tester.ensureVisible(find.text('سجّل دخول'));
    await tester.tap(find.text('سجّل دخول'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('نسيت الباسورد؟'));
    await tester.tap(find.text('نسيت الباسورد؟'));
    await tester.pumpAndSettle();

    expect(find.text('ابعت الكود'), findsOneWidget);
    await tester.tap(find.text('ابعت الكود'));
    await tester.pump();
    expect(find.text('اكتب إيميلك'), findsWidgets); // hint + error

    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.text('ابعت الكود'));
    await tester.pump();
    expect(find.text('الإيميل مش صحيح'), findsOneWidget);
  });
}
