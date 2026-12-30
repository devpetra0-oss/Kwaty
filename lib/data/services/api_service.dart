import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'meeting_backend.dart';
import 'meeting_store.dart';
import '../../core/constants/endpoints.dart';
import '../models/book.dart';
import '../models/live_stream.dart';
import '../models/question.dart';
import '../models/user.dart';
import 'api_log.dart';
import 'session.dart';
import 'social_auth.dart';

/// Error from the API, with a user-facing Arabic message and per-field
/// validation errors (422).
class ApiException implements Exception {
  final int statusCode; // 0 = no connection
  final String message;
  final Map<String, List<String>> fieldErrors;

  const ApiException(
    this.statusCode,
    this.message, [
    this.fieldErrors = const {},
  ]);

  String? field(String name) {
    final e = fieldErrors[name];
    return (e == null || e.isEmpty) ? null : _translate(e.first);
  }

  @override
  String toString() => message;
}

/// The server sends some Laravel validation messages in English; show
/// Arabic for the common ones.
String _translate(String m) {
  final l = m.toLowerCase();
  if (l.contains('has already been taken')) return 'الإيميل ده متسجل قبل كده';
  if (l.contains('must be at least')) {
    final n = RegExp(r'at least (\d+)').firstMatch(m)?.group(1);
    return n == null ? 'قصير جدًا' : 'لازم يكون $n حروف على الأقل';
  }
  if (l.contains('confirmation does not match')) {
    return 'تأكيد الباسورد مش مطابق';
  }
  if (l.contains('at least one letter')) {
    return 'لازم يكون فيه حرف واحد على الأقل';
  }
  if (l.contains('at least one number')) {
    return 'لازم يكون فيه رقم واحد على الأقل';
  }
  if (l.contains('must be a valid email')) return 'الإيميل مش صحيح';
  if (l.contains('field is required')) return 'الخانة دي مطلوبة';
  if (l.contains('may not be greater than') ||
      l.contains('must not be greater than')) {
    return 'طويل جدًا';
  }
  if (l == 'unauthenticated.') return 'محتاج تسجّل دخول تاني';
  if (l.contains('too many')) return 'محاولات كتير، استنى شوية وجرّب تاني';
  return m;
}

class ApiService implements MeetingBackend {
  ApiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
    if (Session.isLoggedIn) 'Authorization': 'Bearer ${Session.token}',
  };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.parse('${Endpoints.baseUrl}$path').replace(queryParameters: q);

  Future<Map<String, dynamic>> _send(
    String method,
    Uri uri,
    Future<http.Response> Function() call, [
    Object? reqBody,
  ]) async {
    final id = ApiLog.request(method, uri, _headers, reqBody);
    final sw = Stopwatch()..start();
    http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on SocketException catch (e) {
      ApiLog.failure(id, method, uri, sw.elapsed, e);
      throw const ApiException(0, 'مفيش اتصال بالسيرفر، اتأكد من النت');
    } on TimeoutException catch (e) {
      ApiLog.failure(id, method, uri, sw.elapsed, e);
      throw const ApiException(0, 'السيرفر مش بيرد، جرّب تاني');
    } on http.ClientException catch (e) {
      ApiLog.failure(id, method, uri, sw.elapsed, e);
      throw const ApiException(0, 'مفيش اتصال بالسيرفر، اتأكد من النت');
    }
    ApiLog.response(id, method, uri, res, sw.elapsed);

    Map<String, dynamic> body = {};
    if (res.body.isNotEmpty) {
      try {
        final d = jsonDecode(utf8.decode(res.bodyBytes));
        if (d is Map<String, dynamic>) body = d;
      } catch (_) {}
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    if (res.statusCode == 401 && Session.isLoggedIn) {
      unawaited(Session.handleUnauthorized());
    }
    final errors = <String, List<String>>{};
    final raw = body['errors'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List) errors['$k'] = v.map((e) => '$e').toList();
      });
    }
    var msg = body['message'] as String? ?? '';
    // Laravel appends " (and N more errors)" to the summary.
    msg = msg.replaceAll(RegExp(r'\s*\(and \d+ more errors?\)'), '');
    if (msg.isEmpty) {
      msg = res.statusCode >= 500
          ? 'حصلت مشكلة في السيرفر، جرّب بعد شوية'
          : 'حصلت مشكلة، جرّب تاني';
    }
    throw ApiException(res.statusCode, _translate(msg), errors);
  }

  Map<String, String> _with(Map<String, String>? extra) =>
      extra == null ? _headers : {..._headers, ...extra};

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? q,
    Map<String, String>? headers,
  ]) {
    final uri = _uri(path, q);
    return _send('GET', uri, () => _client.get(uri, headers: _with(headers)));
  }

  Future<Map<String, dynamic>> _post(
    String path, [
    Object? body,
    Map<String, String>? headers,
  ]) {
    final uri = _uri(path);
    final b = body ?? {};
    return _send(
      'POST',
      uri,
      () => _client.post(uri, headers: _with(headers), body: jsonEncode(b)),
      b,
    );
  }

  Future<Map<String, dynamic>> _delete(String path) {
    final uri = _uri(path);
    return _send(
      'DELETE',
      uri,
      () => _client.delete(uri, headers: _with(null)),
    );
  }

  Future<Map<String, dynamic>> _put(
    String path,
    Object body, [
    Map<String, String>? headers,
  ]) {
    final uri = _uri(path);
    return _send(
      'PUT',
      uri,
      () => _client.put(uri, headers: _with(headers), body: jsonEncode(body)),
      body,
    );
  }

  static String get _platform => Platform.isIOS ? 'ios' : 'android_fcm';

  // ─── App config ───────────────────────────────────

  /// `{data: {update, feast_themes, analytics}}` (see AppConfig).
  /// With [platform] + [version] the answer says if an update is needed.
  Future<Map<String, dynamic>> appConfig({String? platform, String? version}) =>
      _get(Endpoints.appConfig, {
        'platform': ?platform,
        if (platform != null && version != null) 'version': version,
      });

  // ─── Authentication ───────────────────────────────

  /// Creates the account and stores the session.
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    DateTime? birthDate,
    String? deviceToken,
  }) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final d = await _post(Endpoints.register, {
      'name': name,
      'email': email,
      'password': password,
      // No confirm field in the app any more; sent equal for a server
      // that still validates `confirmed`.
      'password_confirmation': password,
      // Optional, YYYY-MM-DD.
      'birth_date': ?(birthDate == null
          ? null
          : '${birthDate.year}-${two(birthDate.month)}-${two(birthDate.day)}'),
      'platform': _platform,
      'device_name': 'quwwati-${Platform.operatingSystem}',
      'device_token': ?deviceToken,
    });
    return _storeSession(d);
  }

  /// Logs in and stores the session.
  Future<AppUser> login({
    required String email,
    required String password,
    String? deviceToken,
  }) async {
    final d = await _post(Endpoints.login, {
      'email': email,
      'password': password,
      'platform': _platform,
      'device_name': 'quwwati-${Platform.operatingSystem}',
      'device_token': ?deviceToken,
    });
    return _storeSession(d);
  }

  /// Signs in with a Firebase ID token from Google / Apple ([SocialAuth]).
  /// The server finds, links or creates the account.
  Future<AppUser> socialLogin({
    required String idToken,
    String? name,
    String? deviceToken,
  }) async {
    final d = await _post(Endpoints.socialLogin, {
      'id_token': idToken,
      'name': ?name,
      'platform': _platform,
      'device_name': 'quwwati-${Platform.operatingSystem}',
      'device_token': ?deviceToken,
    });
    return _storeSession(d);
  }

  /// Forgot password: the server emails a 6-digit code (same answer whether
  /// or not the email has an account). Returns the server's message.
  Future<String> forgotPassword(String email) async {
    final d = await _post(Endpoints.forgotPassword, {'email': email});
    return (d['message'] as String?) ??
        'لو الإيميل ده عليه حساب، هيوصلك كود فيه ٦ أرقام.';
  }

  /// Sets a new password with the emailed code, then stores the session
  /// (the server logs out every other device).
  Future<AppUser> resetPassword({
    required String email,
    required String code,
    required String password,
    String? deviceToken,
  }) async {
    final d = await _post(Endpoints.resetPassword, {
      'email': email,
      'code': code,
      'password': password,
      'password_confirmation': password,
      'platform': _platform,
      'device_name': 'quwwati-${Platform.operatingSystem}',
      'device_token': ?deviceToken,
    });
    return _storeSession(d);
  }

  Future<AppUser> _storeSession(Map<String, dynamic> d) async {
    final user = AppUser.fromJson(d['user'] as Map<String, dynamic>);
    await Session.save(d['token'] as String, user);
    return user;
  }

  /// Revokes the token on the server (best effort) and clears the session.
  Future<void> logout() async {
    try {
      if (Session.isLoggedIn) await _post(Endpoints.logout);
    } catch (_) {
      // Already invalid or offline — still log out locally.
    }
    await SocialAuth.signOut();
    await Session.clear();
  }

  /// «مسح الحساب»: deletes the account on the server, then forgets it here
  /// (Apple / Firebase too) and logs out. Throws [ApiException] if the
  /// server couldn't delete it — then nothing is cleared.
  Future<void> deleteAccount() async {
    await SocialAuth.forgetAccount();
    await _delete(Endpoints.me);
    await SocialAuth.signOut();
    await Session.clear();
  }

  Future<AppUser> me() async {
    final d = await _get(Endpoints.me);
    final user = AppUser.fromJson(d['data'] as Map<String, dynamic>);
    await Session.updateUser(user);
    return user;
  }

  // ─── Device ───────────────────────────────────────

  /// Call whenever Firebase gives a new FCM token.
  Future<void> updateDeviceToken(String deviceToken) => _put(Endpoints.device, {
    'device_token': deviceToken,
    'platform': _platform,
  });

  // ─── Church live (YouTube) ────────────────────────

  /// The church's live now (or null) and the latest lives that ended.
  /// Asked when a live page opens; the server checks YouTube itself.
  Future<LiveStatus> liveStatus() async =>
      LiveStatus.fromJson(await _get(Endpoints.liveCurrent));

  /// The church's live right now, or null when there is none.
  Future<LiveInfo?> liveCurrent() async => (await liveStatus()).live;

  // ─── Questions ────────────────────────────────────

  /// All of the user's questions (follows pagination), newest first as
  /// returned by the server. [answered]: null = all.
  Future<List<Question>> questions({bool? answered, int maxPages = 10}) async {
    final out = <Question>[];
    for (var page = 1; page <= maxPages; page++) {
      final d = await _get(Endpoints.questions, {
        'page': '$page',
        if (answered != null) 'answered': answered ? '1' : '0',
      });
      final list = (d['data'] as List? ?? const []).map(
        (e) => Question.fromJson(e as Map<String, dynamic>),
      );
      out.addAll(list);
      final next = (d['links'] as Map?)?['next'];
      if (next == null) break;
    }
    return out;
  }

  Future<Question> question(int id) async {
    final d = await _get(Endpoints.question(id));
    return Question.fromJson(d['data'] as Map<String, dynamic>);
  }

  /// 422 with the admin-configured message when questions are closed or the
  /// quota is used up — surfaced as [ApiException.message].
  Future<Question> askQuestion(String body) async {
    final d = await _post(Endpoints.questions, {'body': body});
    return Question.fromJson(d['data'] as Map<String, dynamic>);
  }

  Future<QuestionQuota> questionQuota() async =>
      QuestionQuota.fromJson(await _get(Endpoints.questionsQuota));

  // ─── Library ──────────────────────────────────────

  /// Collections (أركان) with their sections — everything the collection
  /// card needs in one call.
  Future<List<BookCollection>> collections() async {
    final d = await _get(Endpoints.collections);
    return [
      for (final c in (d['data'] as List? ?? const []))
        BookCollection.fromJson(c as Map<String, dynamic>),
    ];
  }

  /// Books of a collection and/or section (follows pagination).
  Future<List<Book>> books({
    int? collection,
    int? category,
    String? query,
    int maxPages = 10,
  }) async {
    final out = <Book>[];
    for (var page = 1; page <= maxPages; page++) {
      final d = await _get(Endpoints.books, {
        'page': '$page',
        if (collection != null) 'collection': '$collection',
        if (category != null) 'category': '$category',
        if (query != null && query.isNotEmpty) 'q': query,
      });
      out.addAll([
        for (final b in (d['data'] as List? ?? const []))
          Book.fromJson(b as Map<String, dynamic>),
      ]);
      if ((d['links'] as Map?)?['next'] == null) break;
    }
    return out;
  }

  Future<Book> book(int id) async {
    final d = await _get(Endpoints.book(id));
    return Book.fromJson(d['data'] as Map<String, dynamic>);
  }

  Future<void> saveBookProgress(int id, String cfi, double progression) => _put(
    Endpoints.bookProgress(id),
    {'locator': cfi, 'progression': progression.clamp(0.0, 1.0)},
  );

  /// Downloads the book's .epub into [file] with the Bearer token.
  /// [onProgress] gets 0–1 (null when the size is unknown).
  Future<void> downloadBook(
    Book book,
    File file, {
    void Function(double? progress)? onProgress,
  }) async {
    final uri = Uri.parse(book.downloadUrl);
    final id = ApiLog.request('GET', uri, _headers, null);
    final sw = Stopwatch()..start();
    final req = http.Request('GET', uri)
      ..headers.addAll({..._headers, 'Accept': 'application/epub+zip'});
    http.StreamedResponse res;
    try {
      res = await _client.send(req).timeout(_timeout);
    } on Exception catch (e) {
      ApiLog.failure(id, 'GET', uri, sw.elapsed, e);
      throw const ApiException(0, 'مفيش اتصال بالسيرفر، اتأكد من النت');
    }
    if (res.statusCode != 200) {
      ApiLog.failure(id, 'GET', uri, sw.elapsed, 'HTTP ${res.statusCode}');
      if (res.statusCode == 401 && Session.isLoggedIn) {
        unawaited(Session.handleUnauthorized());
      }
      throw ApiException(res.statusCode, 'مقدرناش ننزّل الكتاب، جرّب تاني');
    }
    final total =
        res.contentLength ?? (book.fileSize > 0 ? book.fileSize : null);
    final tmp = File('${file.path}.part');
    await tmp.parent.create(recursive: true);
    final sink = tmp.openWrite();
    var got = 0;
    try {
      await for (final chunk in res.stream.timeout(_timeout)) {
        sink.add(chunk);
        got += chunk.length;
        onProgress?.call(total == null ? null : got / total);
      }
      await sink.close();
    } catch (e) {
      await sink.close();
      if (tmp.existsSync()) tmp.deleteSync();
      ApiLog.failure(id, 'GET', uri, sw.elapsed, e);
      throw const ApiException(0, 'التحميل وقف، اتأكد من النت وجرّب تاني');
    }
    if (file.existsSync()) file.deleteSync();
    await tmp.rename(file.path);
    ApiLog.done(id, 'GET', uri, sw.elapsed, '200 epub, $got bytes');
  }

  // ─── Hymn meetings (live) ─────────────────────────
  // See docs/meetings_api.md. The host's changes carry X-Host-Token.

  static Map<String, Object?> meetingBody(Meeting m) => {
    'name': m.name,
    'type': m.type,
    'date': m.dateKey,
    'time': m.timeKey,
    'place': m.place,
    'notes': m.notes,
    'color': m.color,
    'hymns': m.hymns,
    'host_controls': m.hostControls,
    'current': m.current,
  };

  /// Create also sends the meeting's permanent [Meeting.uid] and the host's
  /// own token, so a create retried after a lost answer finds the same
  /// meeting instead of making a second one.
  static Map<String, Object?> createBody(Meeting m) => {
    ...meetingBody(m),
    if (m.uid != null) 'uid': m.uid,
    if (m.hostToken != null) 'host_token': m.hostToken,
  };

  /// Puts my meeting on the server → (code, host token, current).
  /// 200 (already created — the first answer was lost) is fine like 201.
  @override
  Future<(String, String, int)> createMeeting(Meeting m) async {
    final d = await _post(Endpoints.meetings, createBody(m));
    final data = (d['data'] is Map ? d['data'] : d) as Map;
    final code = data['code'];
    // The server may keep the token we sent, or make its own.
    final token = data['host_token'] ?? m.hostToken;
    if (code is! String || token is! String) {
      throw const ApiException(0, 'رد السيرفر مش مفهوم');
    }
    return (code.toUpperCase(), token, (data['current'] as num?)?.toInt() ?? 0);
  }

  /// A meeting's {key} in URLs: the code (4 chars, any case) or the uid
  /// (22 chars, case-sensitive — never upper-cased).
  static String meetingKey(String key) =>
      key.length == 4 ? key.toUpperCase() : key;

  @override
  Future<void> updateMeeting(Meeting m) => _put(
    Endpoints.meeting(meetingKey(m.remoteKey!)),
    meetingBody(m),
    {'X-Host-Token': m.hostToken ?? ''},
  );

  /// A meeting by its code (joining by typing it) or uid.
  @override
  Future<Meeting> meetingByCode(String key) async {
    final d = await _get(Endpoints.meeting(meetingKey(key)));
    final data = (d['data'] is Map ? d['data'] : d) as Map;
    final m = Meeting.fromJson({
      ...data.cast<String, Object?>(),
      'id': null,
      'mine': false,
      'host_token': null,
      'created_at': null,
    });
    if (key.length == 4) m.code ??= key.toUpperCase();
    return m;
  }

  /// The hymn being sung now, by the meeting's code or its uid (an offline
  /// QR has only the uid) → (index, hymn id, code when the server tells it).
  @override
  Future<(int, int?, String?)> meetingCurrent(String key) async {
    final d = await _get(Endpoints.meetingCurrent(meetingKey(key)));
    final data = (d['data'] is Map ? d['data'] : d) as Map;
    final code = data['code'];
    return (
      (data['current'] as num?)?.toInt() ?? 0,
      (data['hymn_id'] as num?)?.toInt(),
      code is String && code.isNotEmpty ? code.toUpperCase() : null,
    );
  }

  /// Moves everyone to hymn [index]; returns the index the server kept (it
  /// corrects it from hymn_id when the order differs).
  @override
  Future<int> setMeetingCurrent(Meeting m, int index) async {
    final d = await _put(
      Endpoints.meetingCurrent(meetingKey(m.remoteKey!)),
      {'current': index, 'hymn_id': m.hymns[index]},
      {'X-Host-Token': m.hostToken ?? ''},
    );
    final data = (d['data'] is Map ? d['data'] : d) as Map;
    return (data['current'] as num?)?.toInt() ?? index;
  }
}
