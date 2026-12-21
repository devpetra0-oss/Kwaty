import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:quwwati/data/services/app_config.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/daily_updater.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:quwwati/data/services/session.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:quwwati/presentation/screens/splash/christmas_snow.dart';
import 'package:quwwati/presentation/screens/splash/christmas_splash.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Routes pushed after the splash.
class _Seen extends NavigatorObserver {
  final names = <String?>[];
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      names.add(newRoute?.settings.name);
}

/// Advances [d] of fake time in 60 fps frames (the logo moves at most one
/// short step per frame), letting real async work (prefs) run now and then.
Future<void> _run(WidgetTester t, Duration d) async {
  const step = Duration(microseconds: 16667);
  var i = 0;
  for (var e = Duration.zero; e < d; e += step) {
    if (i++ % 10 == 0) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
    }
    await t.pump(step);
  }
}

/// Waits (in real time, fake clock still) until both Lottie files are
/// loaded and the splash shows them, then lets the first frames be drawn.
Future<void> _untilReady(WidgetTester t) async {
  for (var i = 0; i < 400 && find.byType(Lottie).evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
  }
  expect(find.byType(Lottie), findsWidgets); // logo+background, or holy family
  await t.pump();
  await t.pump();
}

/// An app-config `data` like the server's.
Map<String, dynamic> _config({
  List<String> active = const [],
  List<String> on = const ['christmas'],
  bool featureOn = true,
}) => {
  'update': null,
  'feast_themes': {
    'enabled': featureOn,
    'active_keys': active,
    'themes': [
      for (final k in ['christmas', 'easter'])
        {'key': k, 'name': k, 'enabled': on.contains(k)},
    ],
  },
  'analytics': {'enabled': true},
};

Future<void> _loadFonts() async {
  const families = {
    'Almarai': ['Light', 'Regular', 'Bold', 'ExtraBold'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final w in e.value) {
      final bytes = File('assets/fonts/${e.key}-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
    ReadingDb.factoryOverride = databaseFactoryFfi;
    ReadingDb.pathOverride = inMemoryDatabasePath;
    DailyStore.factoryOverride = databaseFactoryFfi;
    DailyStore.pathOverride =
        '${Directory.systemTemp.createTempSync().path}/daily_remote.db';
    await DailyDb.forDate(DateTime.now());
  });

  // Each test runs in its own fake-time zone; a composition cached by an
  // earlier test would never resolve in the next one.
  // No feast unless a test sets one (no server in tests).
  setUp(() {
    Lottie.cache.clear();
    AppConfig.fetchOverride = () async => {'data': _config()};
  });

  test('feast theme: active, enabled and supported', () {
    expect(AppConfig.feastFrom(_config(active: ['christmas'])), 'christmas');
    expect(AppConfig.feastFrom(_config()), isNull);
    // Listed active but disabled in themes / the whole feature off.
    expect(AppConfig.feastFrom(_config(active: ['christmas'], on: [])), isNull);
    expect(
      AppConfig.feastFrom(_config(active: ['christmas'], featureOn: false)),
      isNull,
    );
    // Active, but no look for it in the app yet.
    expect(
      AppConfig.feastFrom(_config(active: ['easter'], on: ['easter'])),
      isNull,
    );
    expect(AppConfig.feastFrom(null), isNull);
  });

  Future<_Seen> start(
    WidgetTester t, {
    bool loggedIn = false,
    bool reduceMotion = false,
    String? savedFeast,
    Map<String, Object>? prefs,
  }) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(
      prefs ?? {if (loggedIn) 'api_token': 'tok', 'app_feast': ?savedFeast},
    );
    Session.token = null;
    final seen = _Seen();
    await t.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: reduceMotion,
        ),
        child: MaterialApp(
          onGenerateRoute: AppRouter.generateRoute,
          initialRoute: Routes.splash,
          navigatorObservers: [seen],
          builder: (_, c) =>
              Directionality(textDirection: TextDirection.rtl, child: c!),
        ),
      ),
    );
    return seen;
  }

  testWidgets('waits for the logo, then → login (not logged in)', (t) async {
    final seen = await start(t);
    // Plain cream (like the native splash) until both files are loaded.
    expect(find.byType(Lottie), findsNothing);
    await _untilReady(t);

    // Loading is done at 2 s, but the logo (~2.7 s) + hold (0.8 s) isn't.
    await _run(t, const Duration(seconds: 2));
    expect(seen.names, isEmpty);
    expect(find.text('جاري التحميل…'), findsOneWidget);

    await _run(t, const Duration(seconds: 1)); // logo ends
    expect(find.text('أهلاً بيك'), findsOneWidget);
    expect(seen.names, isEmpty); // still holding

    await _run(t, const Duration(seconds: 1));
    expect(seen.names, [Routes.login]);
    await _run(t, const Duration(seconds: 1)); // 700 ms fade
    expect(find.text('أهلاً بيك في قوتي'), findsOneWidget);
  });

  testWidgets('logged in → main', (t) async {
    final seen = await start(t, loggedIn: true);
    await _untilReady(t);
    await _run(t, const Duration(seconds: 6));
    expect(seen.names, [Routes.main]);
    await t.pumpWidget(const SizedBox());
    await _run(t, const Duration(seconds: 3));
  });

  testWidgets('home icons: recorded once, prepared by the next splash', (
    t,
  ) async {
    // Launch 1: the home opens and its SVGs are remembered.
    await start(t, loggedIn: true);
    await _untilReady(t);
    await _run(t, const Duration(seconds: 6));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    final saved = (await SharedPreferences.getInstance()).getStringList(
      'home_warmup_svgs',
    );
    expect(saved, isNotNull);
    expect(saved!.length, greaterThan(10));
    await t.pumpWidget(const SizedBox());
    await _run(t, const Duration(seconds: 3));

    // Launch 2 (empty SVG cache): the splash prepares them before leaving.
    svg.cache.clear();
    Lottie.cache.clear(); // as in a new process (see setUp)
    final seen = await start(
      t,
      prefs: {'api_token': 'tok', 'home_warmup_svgs': saved},
    );
    await _untilReady(t);
    await _run(t, const Duration(seconds: 2));
    expect(seen.names, isEmpty); // still on the splash
    // All of them parsed into flutter_svg's cache (the splash's own SVGs
    // aren't there: the usual look has none).
    expect(svg.cache.count, greaterThanOrEqualTo(saved.length));
    await _run(t, const Duration(seconds: 4));
    expect(seen.names, [Routes.main]);
    await t.pumpWidget(const SizedBox());
    await _run(t, const Duration(seconds: 3));
  });

  testWidgets('reduced motion: full logo, leaves once loading is done', (
    t,
  ) async {
    final seen = await start(t, reduceMotion: true);
    await _untilReady(t);
    await _run(t, const Duration(milliseconds: 1000));
    expect(seen.names, isEmpty); // loading takes 2 s
    await _run(t, const Duration(milliseconds: 1500));
    expect(seen.names, [Routes.login]);
  });

  testWidgets('a new feast from the server shows from the next launch', (
    t,
  ) async {
    AppConfig.fetchOverride = () async => {
      'data': _config(active: ['christmas']),
    };
    await start(t);
    await _untilReady(t);
    // This launch: what was saved (nothing) — the server isn't waited for.
    expect(find.byType(ChristmasSplashView), findsNothing);
    await t.runAsync(() => AppConfig.refreshing!);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_feast'), 'christmas'); // for next time
    await t.pumpWidget(const SizedBox());
    await _run(t, const Duration(seconds: 6));

    // Feast over on the server: saved one cleared for the launch after.
    AppConfig.fetchOverride = () async => {'data': _config()};
    await start(t, savedFeast: 'christmas');
    await _untilReady(t);
    expect(find.byType(ChristmasSplashView), findsOneWidget);
    await t.runAsync(() => AppConfig.refreshing!);
    expect(
      (await SharedPreferences.getInstance()).getString('app_feast'),
      isNull,
    );
    await t.pumpWidget(const SizedBox());
    await _run(t, const Duration(seconds: 6));
  });

  testWidgets('christmas theme: its look, then → login as usual', (t) async {
    final seen = await start(t, savedFeast: 'christmas');
    await _untilReady(t); // holy family + snow
    expect(find.byType(ChristmasSnow), findsOneWidget);
    expect(find.byType(ChristmasSplashView), findsOneWidget);
    expect(find.text('قوتي'), findsOneWidget);

    await _run(t, const Duration(seconds: 2));
    expect(find.textContaining('عيد ميلاد'), findsOneWidget);
    expect(seen.names, isEmpty); // the holy family takes 4 s

    await _run(t, const Duration(seconds: 3)); // 4 s + 0.8 s hold
    expect(seen.names, [Routes.login]);
    await _run(t, const Duration(seconds: 1));
  });

  testWidgets('a slow frame pauses the logo instead of skipping its start', (
    t,
  ) async {
    await start(t);
    await _untilReady(t);
    // One 2-second hitch (e.g. first draw on a slow phone)…
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    // …moves the logo only a short step, so the bar (after frame 80)
    // hasn't appeared and the logo is far from done.
    final logo = t.widget<Lottie>(
      find.byWidgetPredicate((w) => w is Lottie && w.controller != null),
    );
    expect(logo.controller!.value, lessThan(0.1));
    await _run(t, const Duration(seconds: 2));
    expect(find.text('أهلاً بيك'), findsNothing); // still playing
    await _run(t, const Duration(seconds: 1));
    expect(find.text('أهلاً بيك'), findsOneWidget);
    await _run(t, const Duration(seconds: 3));
  });
}
