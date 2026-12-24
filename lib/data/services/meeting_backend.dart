import 'meeting_store.dart';

/// Where hymn meetings live online, so attendees can join by code and
/// follow the hymn the host is on. [FirestoreMeetings] in the app;
/// the Laravel API ([ApiService]) implements it too (older backend, tests).
///
/// Errors are [ApiException]s with HTTP-like codes, which [MeetingLive]
/// already knows how to handle: 0 no connection (retry), 403 not the host,
/// 404 no such meeting, 409 the uid belongs to someone else's meeting.
abstract interface class MeetingBackend {
  /// Puts my meeting online → (join code, host token, current index).
  /// Sent again after a lost answer, it returns the same meeting.
  Future<(String, String, int)> createMeeting(Meeting m);

  /// Sends my meeting's details and hymn list.
  Future<void> updateMeeting(Meeting m);

  /// A meeting by its 4-char code or its uid (offline QR), as a joined copy.
  Future<Meeting> meetingByCode(String key);

  /// The hymn being sung → (index, hymn id, join code if known).
  Future<(int, int?, String?)> meetingCurrent(String key);

  /// Moves everyone to hymn [index]; returns the index kept.
  Future<int> setMeetingCurrent(Meeting m, int index);
}

/// A backend that pushes changes (Firestore) instead of being polled.
abstract interface class MeetingWatcher {
  /// The hymn being sung, every time the host moves → (index, hymn id,
  /// join code). Errors while the meeting can't be reached.
  Stream<(int, int?, String?)> watchCurrent(String key);
}
