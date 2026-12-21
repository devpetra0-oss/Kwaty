import 'package:shared_preferences/shared_preferences.dart';
import '../models/question.dart';

/// Tracks which answered questions the user has already opened in the inbox,
/// to drive the unread badge on "بريدك".
class SeenAnswers {
  SeenAnswers._();
  static const _k = 'seen_answer_ids';

  static Future<Set<int>> _load() async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList(_k) ?? const [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
  }

  static Future<int> unreadCount(List<Question> questions) async {
    final seen = await _load();
    return questions.where((q) => q.answered && !seen.contains(q.id)).length;
  }

  static Future<void> markSeen(List<Question> questions) async {
    final seen = await _load();
    seen.addAll(questions.where((q) => q.answered).map((q) => q.id));
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, seen.map((e) => '$e').toList());
  }
}
