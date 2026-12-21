import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/daily_journey.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'journey: steps marked today, other routes ignored, new day resets',
    () async {
      SharedPreferences.setMockInitialValues({});
      await DailyJourney.load();
      expect(DailyJourney.done.value, isEmpty);

      await DailyJourney.mark('/daily/new-day');
      await DailyJourney.mark('/daily/fathers'); // not a journey step
      await DailyJourney.mark(null);
      expect(DailyJourney.done.value, {'/daily/new-day'});

      await DailyJourney.load(); // survives a restart the same day
      expect(DailyJourney.done.value, {'/daily/new-day'});

      // Saved on another day: today starts empty.
      SharedPreferences.setMockInitialValues({
        'journey.day': '2000-1-1',
        'journey.done': ['/daily/new-day', '/daily/training'],
      });
      await DailyJourney.load();
      expect(DailyJourney.done.value, isEmpty);
    },
  );
}
