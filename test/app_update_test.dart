import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/app_config.dart';
import 'package:quwwati/data/services/app_update.dart';
import 'package:quwwati/presentation/widgets/update_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _config(String status, {String? min, String? latest}) => {
  'data': {
    'update': {
      'platform': 'android',
      'status': status,
      'latest_version': latest,
      'min_version': min,
      'store_url': 'https://play.google.com/store/apps/details?id=x',
      'message': null,
    },
    'feast_themes': {'enabled': false, 'active_keys': [], 'themes': []},
    'analytics': {'enabled': true},
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppConfig.update.value = null;
    AppConfig.versionOverride = '1.0.0';
    AppConfig.platformOverride = 'android';
  });

  Future<void> launch(Map<String, dynamic> answer) async {
    AppConfig.fetchOverride = () async => answer;
    await AppConfig.load();
    await AppConfig.refreshing;
  }

  test('versions compare number by number', () {
    expect(AppUpdate.compareVersions('1.2.10', '1.2.9'), 1);
    expect(AppUpdate.compareVersions('1.0', '1.0.0'), 0);
    expect(AppUpdate.compareVersions('1.0.0+5', '1.0.1'), -1);
    expect(AppUpdate.compareVersions('2', '1.9.9'), 1);
  });

  test('required: shown, and blocks the next launch even offline', () async {
    await launch(_config('required', min: '1.1.0', latest: '1.1.0'));
    expect(AppConfig.update.value?.required, isTrue);

    // Next launch, no server: still blocked from what was saved.
    AppConfig.update.value = null;
    AppConfig.fetchOverride = () async => throw Exception('offline');
    await AppConfig.load();
    expect(AppConfig.update.value?.required, isTrue);
    await AppConfig.refreshing;
    expect(AppConfig.update.value?.required, isTrue);

    // Updated to 1.1.0: the saved one no longer applies.
    AppConfig.update.value = null;
    AppConfig.versionOverride = '1.1.0';
    await AppConfig.load();
    expect(AppConfig.update.value, isNull);
  });

  test('the server lifting it clears the saved one', () async {
    await launch(_config('required', min: '1.1.0'));
    await launch(_config('none'));
    expect(AppConfig.update.value, isNull);
    AppConfig.fetchOverride = () async => throw Exception('offline');
    await AppConfig.load();
    expect(AppConfig.update.value, isNull);
  });

  test('optional: «بعدين» hides it until a newer version', () async {
    await launch(_config('optional', latest: '1.2.0'));
    expect(AppConfig.update.value?.optional, isTrue);
    await AppConfig.skipOptional();
    expect(AppConfig.update.value, isNull);

    await launch(_config('optional', latest: '1.2.0'));
    expect(AppConfig.update.value, isNull);

    await launch(_config('optional', latest: '1.3.0'));
    expect(AppConfig.update.value?.latestVersion, '1.3.0');
  });

  test('the request carries platform and version', () async {
    AppConfig.fetchOverride = null;
    // Not sent to a server here; just check what load() worked out.
    AppConfig.fetchOverride = () async => _config('none');
    await AppConfig.load();
    expect(AppConfig.platform, 'android');
    expect(AppConfig.version, '1.0.0');
  });

  group('gate', () {
    Future<void> pump(WidgetTester t) => t.pumpWidget(
      MaterialApp(
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: UpdateGate(
            child: Scaffold(body: Center(child: Text('الرئيسية'))),
          ),
        ),
      ),
    );

    testWidgets('required covers the app', (t) async {
      AppConfig.update.value = const AppUpdate(
        status: 'required',
        minVersion: '1.1.0',
        latestVersion: '1.1.0',
      );
      await pump(t);
      expect(find.text('فيه إصدار جديد من قوتي'), findsOneWidget);
      expect(find.text('حدّث من Google Play'), findsOneWidget);
      // The app under it can't be tapped.
      expect(find.text('الرئيسية').hitTestable(), findsNothing);
    });

    testWidgets('optional card, «بعدين» closes it', (t) async {
      AppConfig.update.value = const AppUpdate(
        status: 'optional',
        latestVersion: '1.2.0',
      );
      await pump(t);
      expect(find.text('فيه إصدار جديد (1.2.0)'), findsOneWidget);
      expect(find.text('الرئيسية').hitTestable(), findsOneWidget);
      await t.tap(find.text('بعدين'));
      await t.pumpAndSettle();
      expect(find.text('فيه إصدار جديد (1.2.0)'), findsNothing);
    });

    testWidgets('nothing to update → just the app', (t) async {
      await pump(t);
      expect(find.text('الرئيسية'), findsOneWidget);
      expect(find.text('بعدين'), findsNothing);
    });
  });
}
