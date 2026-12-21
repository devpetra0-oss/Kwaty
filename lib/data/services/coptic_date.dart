/// Coptic (Alexandrian) calendar date: 12 months of 30 days + النسيء
/// (5 days, 6 in a Coptic leap year). Year 1 started 29 Aug 284 (Julian).
class CopticDate {
  final int year;
  final int month; // 1 توت … 13 النسيء
  final int day;
  const CopticDate(this.year, this.month, this.day);

  static const monthNames = [
    'توت', 'بابه', 'هاتور', 'كيهك', 'طوبة', 'أمشير', 'برمهات', //
    'برمودة', 'بشنس', 'بؤونة', 'أبيب', 'مسرى', 'النسيء',
  ];

  String get monthName => monthNames[month - 1];

  static const _epoch = 1825030; // Julian Day Number of 1 Thout, year 1

  static bool isLeap(int year) => year % 4 == 3;

  static int daysInMonth(int year, int month) =>
      month < 13 ? 30 : (isLeap(year) ? 6 : 5);

  factory CopticDate.fromGregorian(DateTime d) {
    final jdn = _gregorianToJdn(d.year, d.month, d.day);
    final year = (4 * (jdn - _epoch) + 1463) ~/ 1461;
    final start = _toJdn(year, 1, 1);
    final month = (jdn - start) ~/ 30 + 1;
    final day = jdn - _toJdn(year, month, 1) + 1;
    return CopticDate(year, month, day);
  }

  static CopticDate today() => CopticDate.fromGregorian(DateTime.now());

  DateTime toGregorian() {
    final jdn = _toJdn(year, month, day);
    // Fliegel–Van Flandern inverse.
    var l = jdn + 68569;
    final n = 4 * l ~/ 146097;
    l = l - (146097 * n + 3) ~/ 4;
    final i = 4000 * (l + 1) ~/ 1461001;
    l = l - 1461 * i ~/ 4 + 31;
    final j = 80 * l ~/ 2447;
    final d = l - 2447 * j ~/ 80;
    l = j ~/ 11;
    final m = j + 2 - 12 * l;
    final y = 100 * (n - 49) + i + l;
    return DateTime(y, m, d);
  }

  /// Coptic (Orthodox) Easter Sunday for a Gregorian year (1900–2099):
  /// Julian computus, then +13 days.
  static DateTime easter(int year) {
    final a = year % 4, b = year % 7, c = year % 19;
    final d = (19 * c + 15) % 30;
    final e = (2 * a + 4 * b - d + 34) % 7;
    final month = (d + e + 114) ~/ 31;
    final day = (d + e + 114) % 31 + 1;
    return DateTime(year, month, day + 13);
  }

  CopticDate addDays(int n) =>
      CopticDate.fromGregorian(_shift(toGregorian(), n));

  // Calendar-day shift (DateTime.add would drift across DST changes).
  static DateTime _shift(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);

  static int _toJdn(int y, int m, int d) =>
      _epoch - 1 + 365 * (y - 1) + y ~/ 4 + 30 * (m - 1) + d;

  static int _gregorianToJdn(int y, int m, int d) {
    final a = (14 - m) ~/ 12;
    final yy = y + 4800 - a;
    final mm = m + 12 * a - 3;
    return d +
        (153 * mm + 2) ~/ 5 +
        365 * yy +
        yy ~/ 4 -
        yy ~/ 100 +
        yy ~/ 400 -
        32045;
  }

  @override
  bool operator ==(Object other) =>
      other is CopticDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}
