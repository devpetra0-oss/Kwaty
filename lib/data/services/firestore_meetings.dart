import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';
import 'api_service.dart';
import 'meeting_backend.dart';
import 'meeting_store.dart';

/// Hymn meetings on Cloud Firestore («بنرنم إيه دلوقتي»).
///
/// - `meetings/{uid}`: the meeting (uid = [Meeting.uid], the id in the QR),
///   with `owner` = the host's anonymous Firebase user, `current` and
///   `hymn_id` (the hymn being sung).
/// - `meeting_codes/{CODE}`: the 4-char join code → `uid`.
///
/// Anyone can read one meeting by its id; only its owner can change it
/// (firestore.rules). Attendees follow with a live listener, so a phone
/// reads the meeting once and then only when the host moves.
///
/// Uses its own named Firebase app, so its anonymous sign-in never mixes
/// with the Google / Apple sign-in of [SocialAuth].
class FirestoreMeetings implements MeetingBackend, MeetingWatcher {
  static const _appName = 'meetings';

  /// Meetings are removed some days after their date (a TTL policy on
  /// `expires_at` in the Firebase console).
  static const keepDays = 3;

  static Future<FirebaseApp>? _app;

  static Future<FirebaseApp> _ensureApp() => _app ??=
      () async {
        try {
          return Firebase.app(_appName);
        } on FirebaseException {
          return Firebase.initializeApp(
            name: _appName,
            options: DefaultFirebaseOptions.currentPlatform,
          );
        }
      }().catchError((Object e) {
        _app = null;
        throw e;
      });

  static Future<FirebaseFirestore> _db() async =>
      FirebaseFirestore.instanceFor(app: await _ensureApp());

  /// The host's anonymous user (kept on the phone between app starts).
  static Future<String> _owner() async {
    final auth = FirebaseAuth.instanceFor(app: await _ensureApp());
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
    if (user == null) throw const ApiException(0, 'مش قادرين نوصل دلوقتي');
    return user.uid;
  }

  static Future<DocumentReference<Map<String, dynamic>>> _meeting(
    String uid,
  ) async => (await _db()).collection('meetings').doc(uid);

  static Future<DocumentReference<Map<String, dynamic>>> _code(
    String code,
  ) async => (await _db()).collection('meeting_codes').doc(code);

  /// Letters and digits that can't be mistaken for each other.
  static const _abc = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static String _newCode() {
    final r = Random.secure();
    return List.generate(4, (_) => _abc[r.nextInt(_abc.length)]).join();
  }

  static Map<String, Object?> _body(Meeting m) => {
    ...ApiService.meetingBody(m),
    'hymn_id': m.hymns.isEmpty
        ? null
        : m.hymns[m.current.clamp(0, m.hymns.length - 1)],
    'updated_at': FieldValue.serverTimestamp(),
    'expires_at': Timestamp.fromDate(
      DateTime(m.date.year, m.date.month, m.date.day + keepDays),
    ),
  };

  /// Firestore errors → the codes [MeetingLive] handles.
  static Never _fail(Object e) {
    if (e is ApiException) throw e;
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          throw ApiException(403, 'الاجتماع ده مش بتاعك', const {});
        case 'not-found':
          throw const ApiException(404, 'مفيش اجتماع بالكود ده');
        case 'invalid-argument':
          throw ApiException(422, e.message ?? 'بيانات مش صحيحة');
      }
    }
    throw ApiException(0, 'مش قادرين نوصل دلوقتي ($e)');
  }

  /// The meeting's uid from a code (one read) or the uid itself.
  static Future<String> _uidFor(String key) async {
    if (key.length != 4) return key;
    final snap = await (await _code(key.toUpperCase())).get();
    final uid = snap.data()?['uid'];
    if (uid is! String) throw const ApiException(404, 'مفيش اجتماع بالكود ده');
    return uid;
  }

  @override
  Future<(String, String, int)> createMeeting(Meeting m) async {
    try {
      final uid = m.uid, token = m.hostToken;
      if (uid == null || token == null) {
        throw const ApiException(422, 'الاجتماع ناقصه بيانات');
      }
      final owner = await _owner();
      final db = await _db();
      final ref = await _meeting(uid);
      // The transaction returns what happened (an error thrown inside it
      // may come back wrapped): (code, current), or null code when the
      // uid is someone else's meeting.
      final (String? code, int current, bool taken) = await db.runTransaction((
        tx,
      ) async {
        final old = await tx.get(ref);
        if (old.exists) {
          final d = old.data()!;
          // Mine already (the first answer was lost): same meeting.
          if (d['owner'] == owner && d['code'] is String) {
            return (
              d['code'] as String,
              (d['current'] as num?)?.toInt() ?? 0,
              false,
            );
          }
          return (null, 0, true);
        }
        for (var i = 0; i < 8; i++) {
          final code = _newCode();
          final codeRef = await _code(code);
          if ((await tx.get(codeRef)).exists) continue;
          tx.set(codeRef, {
            'uid': uid,
            'owner': owner,
            'expires_at': _body(m)['expires_at'],
          });
          tx.set(ref, {..._body(m), 'owner': owner, 'code': code});
          return (code, m.current, false);
        }
        return (null, 0, false);
      });
      if (taken) throw const ApiException(409, 'الاجتماع ده متسجل لحد تاني');
      if (code == null) throw const ApiException(0, 'جرّب تاني');
      return (code, token, current);
    } catch (e) {
      _fail(e);
    }
  }

  @override
  Future<void> updateMeeting(Meeting m) async {
    try {
      await (await _meeting(m.uid!)).update(_body(m));
    } catch (e) {
      _fail(e);
    }
  }

  @override
  Future<int> setMeetingCurrent(Meeting m, int index) async {
    try {
      await (await _meeting(m.uid!)).update({
        'current': index,
        'hymn_id': m.hymns[index],
        'updated_at': FieldValue.serverTimestamp(),
      });
      return index;
    } catch (e) {
      _fail(e);
    }
  }

  @override
  Future<Meeting> meetingByCode(String key) async {
    try {
      final uid = await _uidFor(key);
      final snap = await (await _meeting(uid)).get();
      final d = snap.data();
      if (d == null) throw const ApiException(404, 'مفيش اجتماع بالكود ده');
      final m = Meeting.fromJson({
        ...d,
        'id': null,
        'uid': uid,
        'mine': false,
        'host_token': null,
        'created_at': null,
      });
      if (key.length == 4) m.code ??= key.toUpperCase();
      return m;
    } catch (e) {
      _fail(e);
    }
  }

  static (int, int?, String?) _current(Map<String, dynamic> d) => (
    (d['current'] as num?)?.toInt() ?? 0,
    (d['hymn_id'] as num?)?.toInt(),
    d['code'] is String ? d['code'] as String : null,
  );

  @override
  Future<(int, int?, String?)> meetingCurrent(String key) async {
    try {
      final snap = await (await _meeting(await _uidFor(key))).get();
      final d = snap.data();
      if (d == null) throw const ApiException(404, 'مفيش اجتماع بالكود ده');
      return _current(d);
    } catch (e) {
      _fail(e);
    }
  }

  @override
  Stream<(int, int?, String?)> watchCurrent(String key) async* {
    final uid = await _uidFor(key);
    await for (final snap in (await _meeting(uid)).snapshots()) {
      final d = snap.data();
      // Not online yet (offline QR, host not connected): keep waiting.
      if (d == null) {
        yield* Stream.error(const ApiException(404, 'لسه'));
        continue;
      }
      yield _current(d);
    }
  }
}
