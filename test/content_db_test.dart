import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/asset_db.dart';
import 'package:quwwati/data/services/content_db.dart';
import 'package:quwwati/data/services/coptic_date.dart';
import 'package:quwwati/presentation/screens/holy_week/holy_week_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    AssetDb.factoryOverride = databaseFactoryFfi;
    AssetDb.assetDirOverride = Directory('assets/db').absolute.path;
  });

  group('Coptic date', () {
    test('Nayrouz and Christmas', () {
      expect(
        CopticDate.fromGregorian(DateTime(2025, 9, 11)),
        const CopticDate(1742, 1, 1),
      );
      // The year before a Gregorian leap year starts on 12 Sep.
      expect(
        CopticDate.fromGregorian(DateTime(2023, 9, 12)),
        const CopticDate(1740, 1, 1),
      );
      expect(
        CopticDate.fromGregorian(DateTime(2026, 1, 7)),
        const CopticDate(1742, 4, 29),
      );
      expect(
        CopticDate.fromGregorian(DateTime(2025, 11, 23)),
        const CopticDate(1742, 3, 14),
      );
    });
    test('round trip and النسيء', () {
      var d = DateTime(2023, 1, 1);
      for (var i = 0; i < 1500; i++) {
        final c = CopticDate.fromGregorian(d);
        expect(c.toGregorian(), d);
        expect(
          c.day,
          inInclusiveRange(1, CopticDate.daysInMonth(c.year, c.month)),
        );
        d = DateTime(d.year, d.month, d.day + 1);
      }
      expect(
        CopticDate.fromGregorian(DateTime(2027, 9, 11)).month,
        13,
      ); // 6th day of النسيء 1743
    });
  });

  test('Agpya hours and parts', () async {
    final hours = await AgpyaDb.hours();
    expect(hours.length, 9);
    expect(hours.first.name, 'صلاة باكر');
    expect(hours.first.parts, 38);
    final parts = await AgpyaDb.parts(1);
    expect(parts.first.title, 'مقدمة كل ساعة');
    expect(parts.first.text, startsWith('باسم الآب والابن والروح القدس'));
  });

  test('Senksar: 1 توت is النيروز, 29 كيهك has the Difnar', () async {
    final nayrouz = await SenksarDb.day(1, 1);
    expect(nayrouz.entries.first.title, contains('النيروز'));
    expect(nayrouz.entries.length, greaterThan(1));
    final christmas = await SenksarDb.day(4, 29);
    expect(christmas.entries.first.title, 'عيد الميلاد الجديد');
    expect(christmas.hasDifnar, isTrue);
  });

  test('every Coptic day has a row', () async {
    for (var m = 1; m <= 13; m++) {
      for (var d = 1; d <= (m < 13 ? 30 : 6); d++) {
        final day = await SenksarDb.day(m, d);
        expect(day.month, m);
      }
    }
  });

  group('Holy Week', () {
    test('Coptic Easter dates', () {
      expect(CopticDate.easter(2024), DateTime(2024, 5, 5));
      expect(CopticDate.easter(2025), DateTime(2025, 4, 20));
      expect(CopticDate.easter(2026), DateTime(2026, 4, 12));
      expect(CopticDate.easter(2027), DateTime(2027, 5, 2));
    });

    test('current day/night of البصخة', () {
      // 2026: Palm Sunday 5 April … Good Friday 10 April.
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 4, 12)), isNull);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 5, 10)), 1);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 5, 20)), 2);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 6, 9)), 3);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 9, 11)), 9);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 9, 21)), 10);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 10, 15)), 11);
      expect(HolyWeekScreen.currentOrder(DateTime(2026, 4, 10, 22)), isNull);
    });

    test('days, hours and texts', () async {
      final days = await HolyWeekDb.days();
      expect(days.length, 11);
      expect(days.first.$1.name, 'أحد الشعانين');
      expect(days.last.$1.name, 'الجمعة العظيمة');
      expect(days.fold<int>(0, (n, d) => n + d.$2.length), 70);
      for (final d in days) {
        for (final h in d.$2) {
          expect(await HolyWeekDb.hour(h.id), isNotEmpty, reason: h.name);
        }
      }
      final third = days[2].$2.firstWhere(
        (h) => h.name.startsWith('الساعة الثالثة'),
      );
      final s = await HolyWeekDb.hour(third.id);
      expect(s.first.title, 'النبوة');
      expect(s.any((x) => x.title == 'تسبحة البصخة'), isTrue);
      expect(s.expand((x) => x.lines).any((l) => l.co != null), isTrue);
    });
  });

  test('Kiahk Psalmody', () async {
    final parts = await KiahkDb.parts();
    expect(parts.map((p) => p.$1.name), ['صلاة عشية', 'تسبحة نصف الليل']);
    expect(parts.fold<int>(0, (n, p) => n + p.$2.length), 83);
    final majma = parts[1].$2.firstWhere((t) => t.name == 'المجمع');
    final s = await KiahkDb.title(majma.id, majma.name);
    final first = s.first.lines.first;
    expect(first.ar, contains('اشفعى فينا'));
    expect(first.co, startsWith('Ari'));
  });
}
