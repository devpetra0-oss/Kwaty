import 'dart:math';

import 'package:flutter/foundation.dart';

import 'content_db.dart';

/// One round of «آية تيك آواي»: a verse (or its first part) whose words
/// are shuffled for the player to put back in order.
@immutable
class TakeAwayRound {
  /// The part of the verse being played, with its tashkeel (shown at the end).
  final String full;

  /// "مز ٨٤ : ١"
  final String ref;

  /// The words in the right order (no tashkeel or punctuation).
  final List<String> answer;

  /// The same words, shuffled (what the chips show).
  final List<String> shuffled;

  const TakeAwayRound({
    required this.full,
    required this.ref,
    required this.answer,
    required this.shuffled,
  });

  static const minWords = 3;
  static const maxWords = 10;

  static final _marks = RegExp('[\u064B-\u065F\u0670\u0640]');
  static final _punct = RegExp(r'[،,\.؛;:!؟?«»"()\[\]\-–—]');
  static final _clauseEnd = RegExp(r'(?<=[،,\.؛;:!؟?])\s+');

  /// The word as a chip shows it: no tashkeel, tatweel or punctuation.
  static String plain(String w) =>
      w.replaceAll(_marks, '').replaceAll(_punct, '').trim();

  /// The start of [text] that fits a round: whole clauses (cut at ، . ؛ …)
  /// up to [maxWords] words. Null when even the first clause is too long, or
  /// it has fewer than [minWords] words.
  static String? playable(String text) {
    final clauses = text.trim().split(_clauseEnd);
    var taken = '';
    var count = 0;
    for (final c in clauses) {
      final n = _words(c).length;
      if (count + n > maxWords) break;
      taken = taken.isEmpty ? c : '$taken $c';
      count += n;
    }
    if (count < minWords) return null;
    return taken.replaceAll(RegExp(r'[،,؛;:]\s*$'), '').trim();
  }

  static List<String> _words(String s) => [
    for (final w in s.split(RegExp(r'\s+')))
      if (plain(w).isNotEmpty) plain(w),
  ];

  /// A round for [text], or null when it doesn't fit (see [playable]).
  static TakeAwayRound? from(String text, String ref, Random rnd) {
    final full = playable(text);
    if (full == null) return null;
    final answer = _words(full);
    var shuffled = List.of(answer);
    for (var tries = 0; tries < 10; tries++) {
      shuffled = List.of(answer)..shuffle(rnd);
      if (!listEquals(shuffled, answer)) break;
    }
    return TakeAwayRound(
      full: full,
      ref: _arDigits(ref.trim()),
      answer: answer,
      shuffled: shuffled,
    );
  }

  /// [picked] (indexes into [shuffled]) spells the answer.
  bool isCorrect(List<int> picked) =>
      picked.length == answer.length &&
      listEquals([for (final i in picked) shuffled[i]], answer);

  static String _arDigits(String s) => s.replaceAllMapped(
    RegExp('[0-9]'),
    (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
  );
}

/// The verses of «آية اليوم» and «يوم جديد» (365 days each), played in a
/// shuffled order with no repeats until all were played. The first one is
/// today's verse.
class TakeAwayDeck {
  TakeAwayDeck({Random? random, this.today}) : _rnd = random ?? Random();

  final Random _rnd;

  /// Today's verse, played first when it fits.
  final (String, String)? today;

  List<(String, String)> _pool = const [];
  var _next = 0;
  var _first = true;

  /// For tests: replaces the content DB.
  static Future<List<(String, String)>> Function()? versesOverride;

  Future<void> load() async {
    final all = await (versesOverride ?? DailyDb.verses)();
    final seen = <String>{};
    _pool = [
      for (final v in all)
        if (seen.add(v.$1.trim()) && TakeAwayRound.playable(v.$1) != null) v,
    ]..shuffle(_rnd);
  }

  bool get isEmpty => _pool.isEmpty && today == null;

  /// The next round (null only when there are no verses at all).
  TakeAwayRound? next() {
    if (_first) {
      _first = false;
      final t = today;
      final r = t == null ? null : TakeAwayRound.from(t.$1, t.$2, _rnd);
      if (r != null) return r;
    }
    if (_pool.isEmpty) return null;
    if (_next >= _pool.length) {
      _pool.shuffle(_rnd);
      _next = 0;
    }
    final v = _pool[_next++];
    return TakeAwayRound.from(v.$1, v.$2, _rnd);
  }
}
