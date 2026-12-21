import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/core/theme/app_theme.dart';
import 'package:quwwati/navigation/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders every route at the design's phone size (390×844) and fails on any
/// exception or layout overflow.
const _routes = [
  Routes.login,
  Routes.main,
  Routes.verse,
  Routes.takeaway,
  Routes.verseShare,
  Routes.ot,
  Routes.nt,
  Routes.chapters,
  Routes.chapter,
  Routes.library,
  Routes.churchBooks,
  Routes.ask,
  Routes.inbox,
  Routes.favorites,
  Routes.commentary,
  Routes.readings,
  Routes.search,
  Routes.forYou,
  Routes.dailyNewDay,
  Routes.dailyFathers,
  Routes.dailyPrayer,
  Routes.dailyTraining,
  Routes.dailyPuzzle,
  Routes.dailyInfo,
  Routes.dailyLife,
  Routes.meetings,
  Routes.meetingDetails,
  Routes.meetingNew,
  Routes.hymnPicker,
  Routes.hymnSearch,
  Routes.meetingQr,
  Routes.meetingJoin,
  Routes.hymnView,
  Routes.liveHub,
  Routes.livePlayer,
  Routes.liveRecording,
  Routes.liveSchedule,
  Routes.liveReminder,
  Routes.senksar,
  Routes.holyWeek,
  Routes.agpya,
  Routes.agpyaHour,
  Routes.kiahk,
];

Future<void> _pumpRoute(
  WidgetTester tester,
  String route, {
  Map<String, dynamic>? args,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      builder: (c, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      onGenerateRoute: (s) => AppRouter.generateRoute(
        RouteSettings(name: route, arguments: args ?? s.arguments),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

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
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final r in _routes) {
    testWidgets('renders $r', (tester) async {
      await _pumpRoute(tester, r);
      expect(tester.takeException(), isNull);
      addTearDown(tester.view.reset);
    });
  }

  for (var tab = 1; tab <= 4; tab++) {
    testWidgets('renders main tab $tab', (tester) async {
      await _pumpRoute(tester, Routes.main, args: {'tab': tab});
      expect(tester.takeException(), isNull);
      addTearDown(tester.view.reset);
    });
  }

  testWidgets('renders ${Routes.liveFullscreen} landscape', (tester) async {
    await _pumpRoute(tester, Routes.liveFullscreen, size: const Size(844, 390));
    expect(tester.takeException(), isNull);
    addTearDown(tester.view.reset);
  });
}
