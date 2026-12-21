import 'dart:async';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Recorded Bible chapters, moved from the old Android app (table `audio` in
/// kwaty.db). Files live on the church server; every chapter of the 66
/// canonical books has a recording, the deuterocanonical books have none.
class BibleAudio {
  BibleAudio._();

  static const _base = 'https://margerges-church.com/MGH/dbBible/Bible/';

  // Old DB book id → (folder, file prefix). Files are `<prefix>_<NN>.mp3`
  // (chapter zero-padded to 2 digits, except Obadiah which is `Obadiah_1`).
  static const _books = <(String, String)>[
    ('Old_Testament/1_Genesis', 'Gen'),
    ('Old_Testament/2_Exodus', 'Ex'),
    ('Old_Testament/3_Leviticus', 'Lev'),
    ('Old_Testament/4_Numbers', 'Num'),
    ('Old_Testament/5_Deuteronomy', 'Deut'),
    ('Old_Testament/6_Joshua', 'Josh'),
    ('Old_Testament/7_Judges', 'Judg'),
    ('Old_Testament/8_Ruth', 'Ruth'),
    ('Old_Testament/9_1st_Samuel', '1_Sam'),
    ('Old_Testament/10_2nd_Samuel', '2_Sam'),
    ('Old_Testament/11_1st_Kings', '1_Kings'),
    ('Old_Testament/12_2nd_Kings', '2_Kings'),
    ('Old_Testament/13_1st_Chronicles', '1_Chr'),
    ('Old_Testament/14_2nd_Chronicles', '2_Chr'),
    ('Old_Testament/15_Ezra', 'Ezra'),
    ('Old_Testament/16_Nehemiah', 'Neh'),
    ('Old_Testament/17_Esther', 'Esth'),
    ('Old_Testament/18_Job', 'Job'),
    ('Old_Testament/19_Psalms', 'Ps'),
    ('Old_Testament/20_Proverbs', 'Prov'),
    ('Old_Testament/21_Ecclesiastes', 'Eccl'),
    ('Old_Testament/22_Song_of_Solomon', 'Song'),
    ('Old_Testament/23_Isaiah', 'Isa'),
    ('Old_Testament/24_Jeremiah', 'Jer'),
    ('Old_Testament/25_Lamentations', 'Lam'),
    ('Old_Testament/26_Ezekiel', 'Ezek'),
    ('Old_Testament/27_Daniel', 'Dan'),
    ('Old_Testament/28_Hosea', 'Hos'),
    ('Old_Testament/29_Joel', 'Joel'),
    ('Old_Testament/30_Amos', 'Am'),
    ('Old_Testament/31_Obadiah', 'Obadiah'),
    ('Old_Testament/32_Jonah', 'Jon'),
    ('Old_Testament/33_Micah', 'Mic'),
    ('Old_Testament/34_Nahum', 'Nah'),
    ('Old_Testament/35_Habakkuk', 'Hab'),
    ('Old_Testament/36_Zephaniah', 'Zeph'),
    ('Old_Testament/37_Haggai', 'Hag'),
    ('Old_Testament/38_Zechariah', 'Zech'),
    ('Old_Testament/39_Malachi', 'Mal'),
    ('New_Testament/1_Matthew', 'Mt'),
    ('New_Testament/2_Mark', 'Mk'),
    ('New_Testament/3_Luke', 'Lk'),
    ('New_Testament/4_John', 'Jn'),
    ('New_Testament/5_Acts', 'Acts'),
    ('New_Testament/6_Romans', 'Rom'),
    ('New_Testament/7_1st_Corinthians', '1_Cor'),
    ('New_Testament/8_2nd_Corinthians', '2_Cor'),
    ('New_Testament/9_Galatians', 'Gal'),
    ('New_Testament/10_Ephesians', 'Eph'),
    ('New_Testament/11_Philippians', 'Phil'),
    ('New_Testament/12_Colossians', 'Col'),
    ('New_Testament/13_1st_Thessalonians', '1_Thess'),
    ('New_Testament/14_2nd_Thessalonians', '2_Thess'),
    ('New_Testament/15_1st_Timothy', '1_Tim'),
    ('New_Testament/16_2nd_Timothy', '2_Tim'),
    ('New_Testament/17_Titus', 'Titus'),
    ('New_Testament/18_Philemon', 'Philemon'),
    ('New_Testament/19_Hebrews', 'Heb'),
    ('New_Testament/20_James', 'Jas'),
    ('New_Testament/21_1st_Peter', '1_Pet'),
    ('New_Testament/22_2nd_Peter', '2_Pet'),
    ('New_Testament/23_1st_John', '1_Jn'),
    ('New_Testament/24_2nd_John', '2_Jn'),
    ('New_Testament/25_3rd_John', '3_Jn'),
    ('New_Testament/26_Jude', 'Jude'),
    ('New_Testament/27_Revelation', 'Rev'),
  ];

  /// App book id (see `otGroups`/`ntGroups`: 1–39 OT, 40–48 deuterocanon,
  /// 49–75 NT) → old DB id, or null when there is no recording.
  static int? _oldId(int bookId) {
    if (bookId >= 1 && bookId <= 39) return bookId;
    if (bookId >= 49 && bookId <= 75) return bookId - 9;
    return null;
  }

  /// URL of the chapter recording, or null if the book has none.
  static String? url(int bookId, int chapter) {
    final id = _oldId(bookId);
    if (id == null || chapter < 1) return null;
    final (dir, prefix) = _books[id - 1];
    final n = prefix == 'Obadiah' ? '$chapter' : '$chapter'.padLeft(2, '0');
    return '$_base$dir/${prefix}_$n.mp3';
  }

  static bool has(int bookId) => _oldId(bookId) != null;
}

/// Plays a whole book as a playlist: starts at the chosen chapter and moves
/// on to the next one by itself. Keeps playing in the background with
/// controls in the notification / lock screen (just_audio_background).
class ChapterPlayer {
  ChapterPlayer._();
  static final instance = ChapterPlayer._();

  /// Call once from main() before runApp.
  static Future<void> init() => JustAudioBackground.init(
    androidNotificationChannelId: 'com.petra.quwwati.bible_audio',
    androidNotificationChannelName: 'الاستماع للكتاب المقدس',
    androidNotificationOngoing: true,
    // White silhouette (status bar icons must be single-colour).
    androidNotificationIcon: 'drawable/ic_stat_quwwati',
  );

  AudioPlayer? _p;
  AudioPlayer get player => _p ??= _create();

  int? _bookId;
  int _firstChapter = 1; // chapter of playlist index 0

  /// Book currently loaded in the player (app book id), if any.
  int? get bookId => _bookId;

  /// Chapter currently loaded in the player, if any.
  int? get chapter {
    final i = _p?.currentIndex;
    return (_bookId == null || i == null) ? null : _firstChapter + i;
  }

  bool isCurrent(int bookId, int chapter) =>
      _bookId == bookId && this.chapter == chapter;

  AudioPlayer _create() {
    final p = AudioPlayer();
    // End of the last chapter: rewind so the button shows "play" again.
    p.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) {
        p.pause();
        p.seek(Duration.zero, index: 0);
      }
    });
    return p;
  }

  /// Loads [bookName] chapters [chapter]..[lastChapter] and starts playing.
  Future<void> playBook({
    required int bookId,
    required String bookName,
    required int chapter,
    required int lastChapter,
  }) async {
    final sources = <AudioSource>[
      for (var c = chapter; c <= lastChapter; c++)
        AudioSource.uri(
          Uri.parse(BibleAudio.url(bookId, c)!),
          tag: MediaItem(
            id: '$bookId:$c',
            title: '$bookName · الأصحاح $c',
            album: bookName,
            artist: 'قُوَّتِي · الكتاب المقدس',
          ),
        ),
    ];
    _bookId = null; // not "current" until loaded
    await player.setAudioSources(sources, initialIndex: 0);
    _bookId = bookId;
    _firstChapter = chapter;
    unawaited(player.play());
  }

  Future<void> stop() async {
    _bookId = null;
    await _p?.stop();
  }
}
