import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/presentation/screens/login/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final l = FontLoader('Almarai');
    for (final w in ['Light', 'Regular', 'Bold', 'ExtraBold']) {
      final b = File('assets/fonts/Almarai-$w.ttf').readAsBytesSync();
      l.addFont(Future.value(ByteData.view(b.buffer)));
    }
    await l.load();
  });

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 1000) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: LoginScreen(),
      ),
    );
    // The screen opens on login; switch to a new account.
    await t.ensureVisible(find.text('اعمل حساب جديد'));
    await t.tap(find.text('اعمل حساب جديد'));
    await t.pumpAndSettle();
  }

  Future<void> tryPassword(WidgetTester t, String pass) async {
    await t.enterText(find.byType(TextField).at(0), 'مينا');
    await t.enterText(find.byType(TextField).at(1), 'mina@example.com');
    await t.enterText(find.byType(TextField).at(2), pass);
    await t.tap(find.text('ابدأ رحلتك'));
    await t.pump();
  }

  testWidgets('signup: no confirm field; birthday is optional', (t) async {
    await open(t);
    expect(find.text('تأكيد الباسورد'), findsNothing);
    expect(find.text('عيد الميلاد (اختياري)'), findsOneWidget);
    // name, email, password, birthday
    expect(find.byType(TextField), findsNWidgets(4));
  });

  testWidgets('signup: 8 at least, with a letter and a digit', (t) async {
    await open(t);
    await tryPassword(t, 'abc1234');
    expect(find.text('لازم يكون ٨ حروف على الأقل'), findsOneWidget);

    for (final bad in ['12345678', '19820417', 'kolosana']) {
      await tryPassword(t, bad);
      expect(
        find.text('لازم يكون فيه حرف ورقم على الأقل'),
        findsOneWidget,
        reason: bad,
      );
    }

    // Accepted: a letter and a digit, Arabic digits too.
    for (final ok in ['mina2024', '1982mina', 'مينا١٩٨٢٠']) {
      await tryPassword(t, ok);
      expect(find.text('لازم يكون ٨ حروف على الأقل'), findsNothing, reason: ok);
      expect(
        find.text('لازم يكون فيه حرف ورقم على الأقل'),
        findsNothing,
        reason: ok,
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
    }
  });

  testWidgets('signup: birthday picked from the calendar, then cleared', (
    t,
  ) async {
    await open(t);
    final birth = find.byType(TextField).at(3);
    await t.ensureVisible(birth);
    await t.pump();
    await t.tap(birth);
    await t.pumpAndSettle();
    expect(find.text('عيد ميلادك'), findsOneWidget); // the picker
    final ok = MaterialLocalizations.of(
      t.element(find.byType(LoginScreen)),
    ).okButtonLabel;
    await t.tap(find.text(ok));
    await t.pumpAndSettle();
    final y = DateTime.now().year - 20;
    final ar = y.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]);
    expect(find.text('١ يناير ${ar.join()}'), findsOneWidget);

    final clear = find.bySemanticsLabel('امسح عيد الميلاد');
    await t.ensureVisible(clear);
    await t.tap(clear);
    await t.pump();
    expect(find.text('اختار يوم ميلادك'), findsOneWidget);
  });

  test(
    'register sends birth_date as YYYY-MM-DD, confirmation = password',
    () async {
      SharedPreferences.setMockInitialValues({});
      Map<String, dynamic>? sent;
      final api = ApiService(
        client: MockClient((req) async {
          sent = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"message":"x"}', 422);
        }),
      );
      await api
          .register(
            name: 'مينا',
            email: 'mina@example.com',
            password: 'mina2024',
            birthDate: DateTime(2001, 5, 4),
          )
          .then((_) {}, onError: (_) {});
      expect(sent?['birth_date'], '2001-05-04');
      expect(sent?['password_confirmation'], 'mina2024');

      await api
          .register(name: 'x', email: 'x@example.com', password: 'mina2024')
          .then((_) {}, onError: (_) {});
      expect(sent!.containsKey('birth_date'), isFalse); // optional
    },
  );
}
