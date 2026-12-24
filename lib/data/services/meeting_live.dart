import 'dart:async';

import 'package:flutter/widgets.dart';

import 'api_service.dart';
import 'firestore_meetings.dart';
import 'meeting_backend.dart';
import 'meeting_store.dart';

/// The online side of a hymn meeting: puts the host's meeting online
/// ([FirestoreMeetings], to get a join code) and keeps attendees on the hymn
/// the host is on.
///
/// Everything here is best-effort and works offline-first:
/// - The host's changes are saved on the phone first. Whatever didn't reach
///   the server (no internet) is marked pending and sent again on the next
///   chance — app start, coming back to the app, or every [retryEvery].
/// - Attendees find the meeting by its code, or by its permanent uid when
///   the QR was made offline, so they start following once the host is
///   online.
class MeetingLive with WidgetsBindingObserver {
  MeetingLive._();
  static final _instance = MeetingLive._();

  /// Where meetings live online. Swappable (tests use the HTTP API).
  static MeetingBackend Function() api = FirestoreMeetings.new;

  static const pollEvery = Duration(seconds: 4);
  static const retryEvery = Duration(seconds: 15);

  static Timer? _retry;
  static bool _started = false;

  /// Call once from main(): sends anything left from last time and keeps
  /// retrying while something is pending.
  static void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);
    unawaited(syncPending());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(syncPending());
  }

  static void _scheduleRetry() {
    _retry ??= Timer.periodic(retryEvery, (_) => syncPending());
  }

  static Future<void>? _syncing;

  /// Sends every pending host change. Stops the retry timer when all is in.
  static Future<void> syncPending() => _syncing ??= () async {
    try {
      final list = await MeetingsDb.pending();
      for (final m in list) {
        await _push(m);
      }
      final left = await MeetingsDb.pending();
      if (left.isEmpty) {
        _retry?.cancel();
        _retry = null;
      } else {
        _scheduleRetry();
      }
    } catch (e) {
      debugPrint('meeting: sync failed: $e');
    } finally {
      _syncing = null;
    }
  }();

  /// Host: saves the meeting and puts it on the server (now, or later when
  /// there's internet). Returns the saved meeting.
  static Future<Meeting> publish(Meeting m) async {
    if (!m.mine) return m;
    m.needsPublish = true;
    await MeetingsDb.save(m, notify: false);
    await _push(m);
    return m;
  }

  /// Host: moves everyone to hymn [index].
  static Future<void> setCurrent(Meeting m, int index) async {
    if (index < 0 || index >= m.hymns.length) return;
    m.current = index;
    if (m.mine && m.hostControls) m.pendingCurrent = true;
    await MeetingsDb.save(m, notify: false);
    if (m.mine && m.hostControls) await _push(m);
  }

  /// One send at a time per meeting, in order (two quick "next" taps
  /// must not arrive out of order).
  static final _queues = <String, Future<void>>{};

  static Future<void> _push(Meeting m) {
    final next = (_queues[m.id] ?? Future<void>.value()).then(
      (_) => _pushNow(m),
    );
    _queues[m.id] = next;
    return next.whenComplete(() {
      if (identical(_queues[m.id], next)) _queues.remove(m.id);
    });
  }

  /// Sends what [m] has pending. Network trouble (no internet, 429, 5xx)
  /// keeps it pending for a retry; answers that won't change by retrying
  /// (422 bad data, 403 wrong token) stop it.
  static Future<void> _pushNow(Meeting m, {bool again = false}) async {
    final hadCode = m.code != null;
    var step = 'create';
    try {
      if (m.code == null) {
        final repeat = m.createTried;
        m.createTried = true;
        await MeetingsDb.save(m, notify: false);
        final (code, token, current) = await api().createMeeting(m);
        m
          ..code = code
          ..hostToken = token
          ..needsPublish = repeat; // a repeated create keeps the old data
        if (repeat || current != m.current) m.pendingCurrent = true;
      }
      if (m.needsPublish) {
        step = 'update';
        await api().updateMeeting(m);
        m.needsPublish = false;
      }
      if (m.pendingCurrent && m.hostControls) {
        step = 'current';
        final sent = m.current;
        final kept = await api().setMeetingCurrent(m, sent);
        // Moved again while sending → stays pending for the next push.
        if (m.current == sent) {
          m
            ..current = kept
            ..pendingCurrent = false;
        }
      } else {
        m.pendingCurrent = false;
      }
    } on ApiException catch (e) {
      switch ((e.statusCode, step)) {
        case (409, 'create') when !again:
          // That uid is another meeting's: new token + uid, create again.
          debugPrint('meeting: uid taken (409) → new identity');
          m.newIdentity();
          await MeetingsDb.save(m, notify: false);
          return _pushNow(m, again: true);
        case (422, 'current') when !again:
          // The hymn isn't in the server's list: send the list, then retry.
          m.needsPublish = true;
          await MeetingsDb.save(m, notify: false);
          return _pushNow(m, again: true);
        case (404, 'update' || 'current') when !again:
          // Gone from the server (cleaned up): create it again.
          m
            ..code = null
            ..createTried = false
            ..needsPublish = true
            ..pendingCurrent = true;
          return _pushNow(m, again: true);
        case (403 || 409 || 422 || 404, _):
          // Won't get better by retrying — a bug or someone else's meeting.
          debugPrint(
            'meeting: ${e.statusCode} on $step, stop retrying: ${e.message}',
          );
          m
            ..needsPublish = false
            ..pendingCurrent = false;
        default:
          debugPrint(
            'meeting: push failed on $step (will retry): ${e.message}',
          );
          _scheduleRetry();
      }
    } catch (e) {
      debugPrint('meeting: push failed on $step (will retry): $e');
      _scheduleRetry();
    }
    // Screens showing the QR / status refresh when the code just arrived.
    await MeetingsDb.save(m, notify: !hadCode && m.code != null);
  }

  /// Attendee: joins by typing the code.
  static Future<Meeting> joinByCode(String code) async {
    final m = await api().meetingByCode(code);
    return MeetingsDb.saveJoined(m);
  }
}

/// Polls the server for the hymn the host is on, while a screen is open.
class MeetingFollower {
  final Meeting meeting;

  /// Index of the hymn being sung (null until the first answer).
  final current = ValueNotifier<int?>(null);

  /// Whether the last poll reached the meeting on the server.
  final connected = ValueNotifier<bool>(false);

  /// Bumped when the host changed the hymn list and it was fetched again —
  /// screens reload [Meeting.hymns].
  final hymnsChanged = ValueNotifier<int>(0);

  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;

  MeetingFollower(this.meeting) {
    if (active) current.value = meeting.current;
  }

  /// Following the host. A [MeetingWatcher] backend (Firestore) pushes each
  /// move; any other is polled every [MeetingLive.pollEvery]. Off → attendees
  /// move through the hymns themselves (as in an offline meeting).
  static bool polling = true;

  StreamSubscription<(int, int?, String?)>? _watch;

  /// Joined meetings where the host moves the hymns and the meeting can be
  /// found on the server (code, or the uid of an offline QR).
  bool get active =>
      polling &&
      !meeting.mine &&
      meeting.hostControls &&
      meeting.remoteKey != null;

  void start() {
    if (!active || _timer != null || _watch != null) return;
    final api = MeetingLive.api();
    if (api is MeetingWatcher) {
      _listen(api as MeetingWatcher);
      return;
    }
    _poll();
    _timer = Timer.periodic(MeetingLive.pollEvery, (_) => _poll());
  }

  /// Live updates; after an error (offline, not online yet) listens again
  /// a little later.
  void _listen(MeetingWatcher w) {
    _watch = w
        .watchCurrent(meeting.remoteKey!)
        .listen(
          (c) => _apply(MeetingLive.api(), c.$1, c.$2, c.$3),
          onError: (Object _) {
            if (!_disposed) connected.value = false;
          },
          onDone: () {
            _watch = null;
            if (_disposed) return;
            connected.value = false;
            _timer = Timer(MeetingLive.retryEvery, () {
              _timer = null;
              if (!_disposed) _listen(w);
            });
          },
          cancelOnError: false,
        );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _watch?.cancel();
    _watch = null;
  }

  void dispose() {
    _disposed = true;
    stop();
    current.dispose();
    connected.dispose();
    hymnsChanged.dispose();
  }

  Future<void> _poll() async {
    if (_busy) return;
    _busy = true;
    try {
      final api = MeetingLive.api();
      final (index, hymnId, code) = await api.meetingCurrent(
        meeting.remoteKey!,
      );
      await _apply(api, index, hymnId, code);
    } catch (_) {
      // Not reachable yet (no internet, or the host hasn't been online).
      if (!_disposed) connected.value = false;
    } finally {
      _busy = false;
    }
  }

  /// Moves to the host's hymn (by its id when the orders differ).
  Future<void> _apply(
    MeetingBackend api,
    int index,
    int? hymnId,
    String? code,
  ) async {
    if (_disposed) return;
    try {
      var save = false;
      if (code != null && meeting.code != code) {
        meeting.code = code; // offline QR → now we know the join code
        save = true;
      }
      // Go by the hymn itself: my order may be older than the host's.
      var i = index;
      if (hymnId != null &&
          (i < 0 || i >= meeting.hymns.length || meeting.hymns[i] != hymnId)) {
        i = meeting.hymns.indexOf(hymnId);
        if (i < 0) {
          // A hymn I don't have: the host changed the list → fetch it.
          final fresh = await api.meetingByCode(meeting.remoteKey!);
          if (_disposed) return;
          meeting.hymns = fresh.hymns;
          i = meeting.hymns.indexOf(hymnId);
          if (i < 0) i = index;
          save = true;
          hymnsChanged.value++;
        }
      }
      connected.value = true;
      if (i >= 0 && i < meeting.hymns.length && i != current.value) {
        current.value = i;
        meeting.current = i;
        save = true;
      }
      if (save) unawaited(MeetingsDb.save(meeting, notify: false));
    } catch (_) {
      if (!_disposed) connected.value = false;
    }
  }
}
