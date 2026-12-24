import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quwwati/data/models/user.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/data/services/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Session.load();
    await Session.save(
      'tok-1',
      AppUser.fromJson({'id': 7, 'name': 'مينا', 'email': 'mina@example.com'}),
    );
  });

  test('«مسح الحساب» sends DELETE /me with the token, then logs out', () async {
    http.Request? sent;
    final api = ApiService(
      client: MockClient((r) async {
        sent = r;
        return http.Response(
          jsonEncode({'message': 'اتمسح حسابك.'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await api.deleteAccount();

    expect(sent?.method, 'DELETE');
    expect(sent?.url.path, endsWith('/me'));
    expect(sent?.headers['Authorization'], 'Bearer tok-1');
    expect(Session.isLoggedIn, isFalse);
  });

  test('if the server can\'t delete it, the session stays', () async {
    final api = ApiService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Server Error'}),
          500,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(api.deleteAccount(), throwsA(isA<ApiException>()));
    expect(Session.isLoggedIn, isTrue);
  });
}
