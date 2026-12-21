import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/services/bible_db.dart';
import '../../data/services/home_warmup.dart';
import '../../data/services/push_service.dart';
import '../../data/services/verse_words.dart';
import '../widgets/bottom_nav_bar.dart';
import 'home/home_screen.dart';
import 'bible/bible_screen.dart';
import 'hymns/hymns_screen.dart';
import 'church/church_screen.dart';
import 'settings/settings_screen.dart';

/// Tabs: 0 الرئيسية · 1 الكتاب · 2 ترانيم · 3 كنيستنا · 4 المزيد
class MainShell extends StatefulWidget {
  final int initialTab;
  const MainShell({super.key, this.initialTab = 0});

  /// The tab on screen. Kept-alive tabs listen to it to know when they are
  /// shown again (e.g. كنيستنا asks for the live) or hidden (pause a video).
  static final tab = ValueNotifier<int>(0);

  static const churchTab = 3;

  /// Switch tab from anywhere inside the shell (e.g. a card on Home that
  /// opens the Bible tab). Pops back to the shell first if needed.
  static void goTo(BuildContext context, int tab) {
    final state = context.findAncestorStateOfType<_MainShellState>();
    if (state != null) {
      state._select(tab);
      return;
    }
    Navigator.of(
      context,
    ).popUntil((r) => r.settings.name == '/main' || r.isFirst);
    _MainShellState._current?._select(tab);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static _MainShellState? _current;
  late int _index = widget.initialTab;
  Timer? _bibleWarmUp;

  static const _screens = [
    HomeScreen(),
    BibleScreen(),
    HymnsScreen(),
    ChurchScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // A notification tapped before this page was up opens «مباشر» now.
    PushService.homeShown();
    _current = this;
    MainShell.tab.value = _index;
    // The home's icons are drawn now: remember them, so the next launch's
    // splash prepares them in advance (see HomeWarmup).
    WidgetsBinding.instance.addPostFrameCallback((_) => HomeWarmup.save());
    // The Bible, ready before it's opened: once the home has settled, open
    // its database and read the coloured-words list in the background.
    _bibleWarmUp = Timer(const Duration(milliseconds: 1500), () async {
      await BibleDb.warmUp();
      await VerseWords.warmUp();
    });
  }

  @override
  void dispose() {
    if (_current == this) _current = null;
    _bibleWarmUp?.cancel();
    PushService.homeGone();
    super.dispose();
  }

  void _select(int i) {
    if (mounted && i != _index) {
      setState(() => _index = i);
      MainShell.tab.value = i;
    }
  }

  /// Tabs opened so far. A tab is built the first time it's shown, then
  /// kept alive (as before). Building all five at once on the first frame
  /// (each opening its DBs) froze the move from the splash for ~1 s.
  final _built = <int>{};

  @override
  Widget build(BuildContext context) {
    _built.add(_index);
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _screens.length; i++)
              _built.contains(i) ? _screens[i] : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: BottomNavBar(currentIndex: _index, onTap: _select),
      ),
    );
  }
}
