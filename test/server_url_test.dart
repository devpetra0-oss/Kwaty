import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/core/constants/endpoints.dart';
import 'package:quwwati/data/services/daily_updater.dart';

void main() {
  test(
    'live server: API base and the daily files keep the sub-path',
    () {
      expect(
        Endpoints.baseUrl,
        'https://margerges-church.com/kwaty/public/api/v1',
      );
      expect(
        DailyUpdater.versionUrl.toString(),
        'https://margerges-church.com/kwaty/public/daily/version.json',
      );
      // version.json's "url" is an absolute path on the site root.
      expect(
        DailyUpdater.at('/daily/14-8-2018Daily.xml').toString(),
        'https://margerges-church.com/kwaty/public/daily/14-8-2018Daily.xml',
      );
    },
    skip: const bool.hasEnvironment('API_BASE_URL'),
  );
}
