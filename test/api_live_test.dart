// End-to-end check of ApiService against the real server.
// Skipped by default because it creates a user + question in the database.
// Run with:  flutter test test/api_live_test.dart --dart-define=LIVE_API=true
@Tags(['live'])
library;

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/api_service.dart';
import 'package:quwwati/data/services/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _live = bool.fromEnvironment('LIVE_API');

void main() {
  test('register → me → quota → ask → list → logout', () async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiService();
    final email =
        'claude.test.${DateTime.now().millisecondsSinceEpoch}@example.com';

    // Client-side validation mirrors the server: short password → 422.
    final short = await api
        .register(name: 'x', email: email, password: '123')
        .then<ApiException?>((_) => null, onError: (e) => e as ApiException);
    expect(short?.statusCode, 422);
    // The server's own wording (its rule moves from 10 to 8 with the app).
    expect(short?.field('password'), isNotNull);

    final user = await api.register(
      name: 'تجربة التطبيق',
      email: email,
      password: 'Test1234567',
    );
    expect(user.name, 'تجربة التطبيق');
    expect(Session.isLoggedIn, isTrue);

    expect((await api.me()).email, email);

    final quota = await api.questionQuota();
    expect(quota.acceptingQuestions, isTrue);

    final q = await api.askQuestion('سؤال تجريبي من التطبيق');
    expect(q.body, 'سؤال تجريبي من التطبيق');
    expect(q.answered, isFalse);

    final list = await api.questions();
    expect(list.map((e) => e.id), contains(q.id));
    expect(
      (await api.questions(answered: true)).map((e) => e.id),
      isNot(contains(q.id)),
    );

    final dup = await api
        .register(name: 'x', email: email, password: 'Test1234567')
        .then<ApiException?>((_) => null, onError: (e) => e as ApiException);
    expect(dup?.field('email'), 'الإيميل ده متسجل قبل كده');

    final token = Session.token;
    await api.logout();
    expect(Session.isLoggedIn, isFalse);

    // The revoked token must be rejected.
    Session.token = token;
    final after = await api.me().then<ApiException?>(
      (_) => null,
      onError: (e) => e as ApiException,
    );
    expect(after?.statusCode, 401);

    // Wrong password → Arabic message from the server.
    final bad = await api
        .login(email: email, password: 'wrong-password')
        .then<ApiException?>((_) => null, onError: (e) => e as ApiException);
    expect(bad?.statusCode, 422);
    expect(bad?.message, contains('غير صحيحة'));
  }, skip: !_live);

  test('library: collections → books → download epub → progress', () async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiService();
    await api.register(
      name: 'تجربة المكتبة',
      email: 'claude.test.${DateTime.now().millisecondsSinceEpoch}@example.com',
      password: 'Test1234567',
    );

    final cols = await api.collections();
    expect(cols, isNotEmpty);
    final col = cols.first;
    expect(col.name, isNotEmpty);
    expect(col.sections, isNotEmpty);

    final books = await api.books(collection: col.id);
    expect(books.length, col.booksCount);
    expect(books.every((b) => b.collectionId == col.id), isTrue);
    final book = books.first;

    // EPUB download with the token: a zip ("PK") of the advertised size.
    final dir = await Directory.systemTemp.createTemp('quwwati_book');
    final file = File('${dir.path}/b.epub');
    double? last;
    await api.downloadBook(book, file, onProgress: (p) => last = p);
    final bytes = await file.readAsBytes();
    expect(bytes.length, book.fileSize);
    expect(String.fromCharCodes(bytes.take(2)), 'PK');
    expect(last, 1.0);
    await dir.delete(recursive: true);

    // Reading position round trip.
    const cfi = 'epubcfi(/6/4!/4/2/1:0)';
    await api.saveBookProgress(book.id, cfi, 0.25);
    final again = await api.book(book.id);
    expect(again.progress?.progression, closeTo(0.25, 0.001));
    expect(again.progress?.cfi, cfi);

    await api.logout();
  }, skip: !_live);
}
