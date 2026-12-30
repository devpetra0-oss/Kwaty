import 'package:flutter/material.dart';
import '../presentation/screens/splash/splash_screen.dart';
import '../presentation/screens/login/login_screen.dart';
import '../presentation/screens/main_shell.dart';
import '../presentation/screens/home/for_you_screen.dart';
// Verse
import '../presentation/screens/verse/verse_screen.dart';
import '../presentation/screens/verse/takeaway_screen.dart';
import '../presentation/screens/verse_share/verse_share_screen.dart';
// Bible
import '../presentation/screens/bible/bible_books_screen.dart';
import '../presentation/screens/bible/chapters_screen.dart';
import '../presentation/screens/bible/chapter_content_screen.dart';
import '../data/services/reading_schedule.dart' show ReadingSchedule;
import '../presentation/screens/reading_schedule/reading_schedule_screen.dart';
import '../presentation/screens/reading_schedule/schedule_builder_screen.dart';
// Library / ask / inbox / favorites / commentary / readings / search
import '../presentation/screens/library/library_screen.dart';
import '../presentation/screens/library/church_books_screen.dart';
import '../presentation/screens/ask/ask_screen.dart';
import '../presentation/screens/messages/messages_screen.dart';
import '../presentation/screens/favorites/favorites_screen.dart';
import '../presentation/screens/commentary/commentary_screen.dart';
import '../presentation/screens/readings/readings_screen.dart';
import '../presentation/screens/search/search_screen.dart';
// Daily
import '../presentation/screens/daily/daily_new_day_screen.dart';
import '../presentation/screens/daily/daily_fathers_screen.dart';
import '../presentation/screens/daily/daily_prayer_screen.dart';
import '../presentation/screens/daily/daily_training_screen.dart';
import '../presentation/screens/daily/daily_puzzle_screen.dart';
import '../presentation/screens/daily/daily_info_screen.dart';
import '../presentation/screens/daily/daily_life_screen.dart';
// Meetings
import '../presentation/screens/meetings/meetings_screen.dart';
import '../presentation/screens/meetings/meeting_details_screen.dart';
import '../presentation/screens/meetings/meeting_new_screen.dart';
import '../presentation/screens/meetings/hymn_picker_screen.dart';
import '../presentation/screens/meetings/hymn_search_screen.dart';
import '../presentation/screens/meetings/meeting_qr_screen.dart';
import '../presentation/screens/meetings/meeting_join_screen.dart';
import '../presentation/screens/meetings/hymn_view_screen.dart';
import '../presentation/screens/meetings/meeting_scan_screen.dart';
// Live
import '../presentation/screens/live/live_hub_screen.dart';
import '../presentation/screens/live/live_player_screen.dart';
import '../presentation/screens/live/live_fullscreen_screen.dart';
import '../presentation/screens/live/live_recording_screen.dart';
import '../presentation/screens/live/live_schedule_screen.dart';
import '../presentation/screens/live/live_reminder_screen.dart';
// Extra (no design artboard; restyled with the kit)
import '../presentation/screens/senksar/senksar_screen.dart';
import '../presentation/screens/agpya/agpya_screen.dart';
import '../presentation/screens/kiahk/kiahk_screen.dart';
import '../presentation/screens/common/text_reader_screen.dart';
import '../data/services/content_db.dart';
import '../data/models/book.dart';
import '../presentation/screens/library/book_screen.dart';
import '../presentation/screens/library/collection_screen.dart';
import '../presentation/screens/holy_week/holy_week_screen.dart';

/// All route names. Design artboard name in the comment.
class Routes {
  Routes._();
  static const splash = '/';
  static const login = '/login'; // Login
  static const main = '/main'; // Main + tabs Bible / Hymns / Church / Settings
  static const verse = '/verse'; // Verse
  static const takeaway = '/takeaway'; // TakeAway
  static const verseShare = '/verse-share'; // VerseShare (+ VerseCard*)
  static const ot = '/bible/ot'; // OT
  static const nt = '/bible/nt'; // NT
  static const chapters =
      '/bible/chapters'; // Chapters  args: {bookId, bookName, chapters?}
  static const chapter =
      '/bible/content'; // Chapter   args: {bookId, bookName, chapter}
  static const library = '/library'; // Library
  static const churchBooks = '/books'; // Books
  static const ask = '/ask'; // Ask
  static const inbox = '/inbox'; // Inbox
  static const favorites = '/favorites'; // Favorites
  static const commentary = '/commentary'; // Commentary
  static const readings = '/readings'; // Readings
  static const readingSchedule = '/reading-schedule'; // «جدول قرايتي»
  static const readingScheduleNew = '/reading-schedule/new'; // make one
  static const search = '/search'; // Search
  static const forYou = '/for-you'; // «ليك أنت» → الكل
  static const dailyNewDay = '/daily/new-day';
  static const dailyFathers = '/daily/fathers';
  static const dailyPrayer = '/daily/prayer';
  static const dailyTraining = '/daily/training';
  static const dailyPuzzle = '/daily/puzzle';
  static const dailyInfo = '/daily/info';
  static const dailyLife = '/daily/life';
  static const meetings = '/meetings'; // Meetings
  static const meetingDetails = '/meetings/details'; // MeetingDetails
  static const meetingNew = '/meetings/new'; // MeetingNew
  static const hymnPicker = '/meetings/picker'; // HymnPicker
  static const hymnSearch = '/hymns/search'; // HymnSearch
  static const meetingQr = '/meetings/qr'; // MeetingQR
  static const meetingJoin = '/meetings/join'; // MeetingJoin
  static const meetingScan = '/meetings/scan'; // camera → MeetingJoin
  static const hymnView = '/hymns/view'; // HymnView
  static const liveHub = '/live'; // LiveHub
  static const livePlayer = '/live/player'; // LivePlayer
  static const liveFullscreen = '/live/fullscreen'; // LiveFullscreen
  static const liveRecording = '/live/recording'; // LiveRecording
  static const liveSchedule = '/live/schedule'; // LiveSchedule
  static const liveReminder = '/live/reminder'; // LiveReminder
  static const senksar = '/senksar';
  static const holyWeek = '/holy-week';
  static const agpya = '/agpya';
  static const kiahk = '/kiahk'; // الأبصلمودية الكيهكية
  static const bookCollection =
      '/library/collection'; // args: collection (BookCollection), section (int?)
  static const book = '/library/book'; // args: book (Book)
  static const agpyaHour = '/agpya/hour'; // args: id, name, intro
}

class AppRouter {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    final args = (settings.arguments is Map<String, dynamic>)
        ? settings.arguments as Map<String, dynamic>
        : const <String, dynamic>{};
    switch (settings.name) {
      case Routes.splash:
        return _page(const SplashScreen(), settings);
      case Routes.login:
        return _page(const LoginScreen(), settings);
      case Routes.main:
        return _page(MainShell(initialTab: args['tab'] as int? ?? 0), settings);

      case Routes.verse:
        return _page(const VerseScreen(), settings);
      case Routes.takeaway:
        return _page(const TakeAwayScreen(), settings);
      case Routes.verseShare:
        // args (optional): verse, reference, label — default: verse of the day
        final verse = args['verse'] as String?;
        if (verse == null || verse.isEmpty) {
          return _page(const VerseShareScreen(), settings);
        }
        return _page(
          VerseShareScreen(
            verse: verse,
            reference: args['reference'] as String? ?? '',
            label: args['label'] as String? ?? 'من الكتاب المقدس',
          ),
          settings,
        );

      case Routes.ot:
        return _page(const BibleBooksScreen(testament: 'old'), settings);
      case Routes.nt:
        return _page(const BibleBooksScreen(testament: 'new'), settings);
      case Routes.chapters:
        return _page(
          ChaptersScreen(
            bookId: args['bookId'] as int? ?? 0,
            bookName: args['bookName'] as String? ?? 'إنجيل يوحنا',
            chaptersCount: args['chapters'] as int? ?? 21,
          ),
          settings,
        );
      case Routes.chapter:
        return _page(
          ChapterContentScreen(
            bookId: args['bookId'] as int? ?? 0,
            bookName: args['bookName'] as String? ?? 'إنجيل يوحنا',
            chapter: args['chapter'] as int? ?? 1,
            initialVerse: args['verse'] as int?,
          ),
          settings,
        );

      case Routes.library:
        return _page(const LibraryScreen(), settings);
      case Routes.churchBooks:
        return _page(const ChurchBooksScreen(), settings);
      case Routes.ask:
        return _page(const AskScreen(), settings);
      case Routes.inbox:
      case '/messages':
      case '/questions':
        return _page(const MessagesScreen(), settings);
      case Routes.favorites:
        return _page(const FavoritesScreen(), settings);
      case Routes.commentary:
        // args: bookId, chapter, verse, verseText, reference
        return _page(
          CommentaryScreen(
            bookId: args['bookId'] as int? ?? 52,
            chapter: args['chapter'] as int? ?? 3,
            verse: args['verse'] as int? ?? 16,
            verseText:
                args['verseText'] as String? ??
                'لأَنَّهُ هكَذَا أَحَبَّ اللهُ الْعَالَمَ حَتَّى بَذَلَ ابْنَهُ الْوَحِيدَ، لِكَيْ لاَ يَهْلِكَ كُلُّ مَنْ يُؤْمِنُ بِهِ، بَلْ تَكُونُ لَهُ الْحَيَاةُ الأَبَدِيَّةُ.',
            reference: args['reference'] as String? ?? 'يوحنا ٣ : ١٦',
          ),
          settings,
        );
      case Routes.readings:
        return _page(const ReadingsScreen(), settings);
      case Routes.readingSchedule:
        return _page(const ReadingScheduleScreen(), settings);
      case Routes.readingScheduleNew:
        return _page(
          ScheduleBuilderScreen(
            editing: settings.arguments is ReadingSchedule
                ? settings.arguments as ReadingSchedule
                : null,
          ),
          settings,
        );
      case Routes.search:
        return _page(const SearchScreen(), settings);

      case Routes.forYou:
        return _page(const ForYouScreen(), settings);
      case Routes.dailyNewDay:
        return _page(const DailyNewDayScreen(), settings);
      case Routes.dailyFathers:
        return _page(const DailyFathersScreen(), settings);
      case Routes.dailyPrayer:
        return _page(const DailyPrayerScreen(), settings);
      case Routes.dailyTraining:
        return _page(const DailyTrainingScreen(), settings);
      case Routes.dailyPuzzle:
        return _page(const DailyPuzzleScreen(), settings);
      case Routes.dailyInfo:
        return _page(const DailyInfoScreen(), settings);
      case Routes.dailyLife:
        return _page(const DailyLifeScreen(), settings);

      case Routes.meetings:
        return _page(const MeetingsScreen(), settings);
      case Routes.meetingDetails:
        return _page(const MeetingDetailsScreen(), settings);
      case Routes.meetingNew:
        return _page(const MeetingNewScreen(), settings);
      case Routes.hymnPicker:
        return _page(const HymnPickerScreen(), settings);
      case Routes.hymnSearch:
        return _page(const HymnSearchScreen(), settings);
      case Routes.meetingScan:
        return _page(const MeetingScanScreen(), settings);
      case Routes.meetingQr:
        return _page(const MeetingQrScreen(), settings);
      case Routes.meetingJoin:
        return _page(const MeetingJoinScreen(), settings);
      case Routes.hymnView:
        return _page(const HymnViewScreen(), settings);

      case Routes.liveHub:
        return _page(const LiveHubScreen(), settings);
      case Routes.livePlayer:
        // From a notification: {'videoId': …} plays it before /live/current.
        final args = settings.arguments;
        return _page(
          LivePlayerScreen(
            videoId: args is Map ? args['videoId'] as String? : null,
          ),
          settings,
        );
      case Routes.liveFullscreen:
        return _page(const LiveFullscreenScreen(), settings);
      case Routes.liveRecording:
        return _page(const LiveRecordingScreen(), settings);
      case Routes.liveSchedule:
        return _page(const LiveScheduleScreen(), settings);
      case Routes.liveReminder:
        return _page(const LiveReminderScreen(), settings);

      case Routes.senksar:
        return _page(const SenksarScreen(), settings);
      case Routes.holyWeek:
        return _page(const HolyWeekScreen(), settings);
      case Routes.bookCollection:
        final col = args['collection'];
        if (col is! BookCollection) {
          return _page(const LibraryScreen(), settings);
        }
        return _page(
          CollectionScreen(collection: col, sectionId: args['section'] as int?),
          settings,
        );
      case Routes.book:
        final book = args['book'];
        if (book is! Book) return _page(const LibraryScreen(), settings);
        return _page(BookScreen(book: book), settings);
      case Routes.kiahk:
        return _page(const KiahkScreen(), settings);
      case Routes.agpya:
        return _page(const AgpyaScreen(), settings);
      case Routes.agpyaHour:
        final hourId = args['id'] as int? ?? 1;
        return _page(
          TextReaderScreen(
            title: args['name'] as String? ?? 'الأجبية',
            subtitle: 'الأجبية',
            intro: args['intro'] as String?,
            load: () async => [
              for (final p in await AgpyaDb.parts(hourId))
                ReaderSection(p.title, p.text),
            ],
          ),
          settings,
        );

      default:
        return _page(
          Scaffold(
            body: Center(child: Text('الصفحة غير موجودة: ${settings.name}')),
          ),
          settings,
        );
    }
  }

  static MaterialPageRoute _page(Widget page, RouteSettings settings) =>
      MaterialPageRoute(builder: (_) => page, settings: settings);
}
