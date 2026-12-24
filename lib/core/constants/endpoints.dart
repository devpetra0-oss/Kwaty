/// Kwaty REST API v1 — the live server by default.
///
/// Another server (e.g. the local one) at build/run time, without touching
/// code:
///   flutter run --dart-define=API_BASE_URL=http://192.168.0.47:8000/api/v1
class Endpoints {
  Endpoints._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://margerges-church.com/kwaty/public/api/v1',
  );

  // Authentication
  static const String register = '/auth/register'; // POST
  static const String login = '/auth/login'; // POST
  static const String socialLogin = '/auth/social'; // POST (Google / Apple)
  static const String forgotPassword = '/auth/password/forgot'; // POST
  static const String resetPassword = '/auth/password/reset'; // POST
  static const String logout = '/auth/logout'; // POST (auth)
  static const String me = '/me'; // GET · DELETE = «مسح الحساب» (auth)

  // Device (FCM token)
  static const String device = '/device'; // PUT (auth)

  // Church YouTube live (public) → {live: null | {videoId, title, thumbnail}}
  static const String liveCurrent = '/live/current'; // GET

  // Questions
  static const String questions =
      '/questions'; // GET ?answered=1|0&page= / POST {body}
  static const String questionsQuota = '/questions/quota'; // GET
  static String question(int id) => '/questions/$id'; // GET

  // Library (EPUB books)
  static const String collections = '/library/collections'; // GET
  static const String categories =
      '/library/categories'; // GET ?collection={id}|general
  static const String books = '/books'; // GET ?collection=&category=&q=&page=
  static String book(int id) => '/books/$id'; // GET (with my progress)
  static String bookProgress(int id) =>
      '/books/$id/progress'; // GET / PUT {locator, progression}

  // Hymn meetings (join code + live "which hymn now") — docs/meetings_api.md.
  // Optional: without internet the meeting still works from its QR.
  static const String meetings = '/meetings'; // POST → {code, host_token}
  static String meeting(String code) => '/meetings/$code'; // GET / PUT
  static String meetingCurrent(String code) =>
      '/meetings/$code/current'; // GET / PUT {current, hymn_id}

  // App config (feast themes, update, analytics) — read at the splash.
  static const String appConfig = '/app/config'; // GET (public)

  // Bible (public). The reader's text is bundled (assets/db/bible.db), and
  // so is the list of words with a meaning (assets/holy/bible-words.json);
  // a word's meaning is fetched when it's tapped.
  /// One verse with its words (+ definition), commentary, section and
  /// cross references. [verseId]: "genesis-001-002".
  static String bibleVerse(String verseId) => '/bible/verses/$verseId'; // GET
  /// A book: introduction, commentary {title, author, source}, chapters.
  static String bibleBook(String bookKey) => '/bible/books/$bookKey'; // GET
  static const String bibleDictionary =
      '/bible/dictionary'; // GET ?key={term_key} → {data: {word, definition}}

  // Daily content: static files public/daily/version.json + the XML
  // (see DailyUpdater). Bible, hymns, Agpya… are bundled in assets/db.
}
