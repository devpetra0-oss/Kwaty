import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/meeting_backend.dart';
import 'package:quwwati/data/services/meeting_live.dart';
import 'package:quwwati/data/services/meeting_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A backend that pushes the host's moves, like Firestore.
class _Pushing implements MeetingBackend, MeetingWatcher {
  final moves = StreamController<(int, int?, String?)>.broadcast();
  List<int> hymns = [10, 20, 30];
  int polls = 0;
  int fetches = 0;

  @override
  Stream<(int, int?, String?)> watchCurrent(String key) => moves.stream;

  @override
  Future<(int, int?, String?)> meetingCurrent(String key) async {
    polls++;
    return (0, null, null);
  }

  @override
  Future<Meeting> meetingByCode(String key) async {
    fetches++;
    return Meeting(name: 'x', date: DateTime.now(), hymns: hymns, mine: false);
  }

  @override
  Future<(String, String, int)> createMeeting(Meeting m) async =>
      ('ABCD', m.hostToken!, m.current);

  @override
  Future<void> updateMeeting(Meeting m) async {}

  @override
  Future<int> setMeetingCurrent(Meeting m, int index) async => index;
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    MeetingsDb.factoryOverride = databaseFactoryFfi;
    MeetingsDb.pathOverride =
        '${Directory.systemTemp.createTempSync('watch').path}/meetings.db';
  });

  test('attendee follows pushed moves (no polling)', () async {
    final backend = _Pushing();
    MeetingLive.api = () => backend;
    final m = Meeting(
      name: 'اجتماع',
      date: DateTime.now(),
      hymns: [10, 20, 30],
      mine: false,
      code: 'ABCD',
    );
    final f = MeetingFollower(m)..start();
    expect(f.active, isTrue);

    backend.moves.add((2, 30, 'ABCD'));
    await pumpEventQueue();
    expect(f.current.value, 2);
    expect(f.connected.value, isTrue);

    // The host added a hymn I don't have → the list is fetched once.
    backend.hymns = [10, 20, 30, 40];
    backend.moves.add((3, 40, 'ABCD'));
    await pumpEventQueue();
    expect(f.current.value, 3);
    expect(m.hymns, [10, 20, 30, 40]);
    expect(backend.fetches, 1);

    // Can't reach it → shown as not connected, still listening.
    backend.moves.addError(Exception('offline'));
    await pumpEventQueue();
    expect(f.connected.value, isFalse);
    backend.moves.add((0, 10, 'ABCD'));
    await pumpEventQueue();
    expect(f.current.value, 0);

    expect(backend.polls, 0);
    f.dispose();
  });
}
