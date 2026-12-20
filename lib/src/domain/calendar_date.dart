/// A calendar day with no time of day and no time zone.
///
/// Label dates are plain days, and doing day arithmetic on [DateTime] goes
/// wrong around daylight-saving changes, so the domain layer only uses this
/// type. Arithmetic is done on UTC days, which have no DST.
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate._(this.year, this.month, this.day);

  /// Creates a date and throws an [ArgumentError] if it does not exist.
  factory CalendarDate(int year, int month, int day) {
    if (!isValid(year, month, day)) {
      throw ArgumentError('Invalid date: $year-$month-$day');
    }
    return CalendarDate._(year, month, day);
  }

  /// The day [dateTime] falls on, in the time zone it is expressed in.
  factory CalendarDate.fromDateTime(DateTime dateTime) =>
      CalendarDate._(dateTime.year, dateTime.month, dateTime.day);

  /// The date that is [days] days after 1970-01-01.
  factory CalendarDate.fromEpochDay(int days) {
    final utc = DateTime.fromMillisecondsSinceEpoch(
      days * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return CalendarDate._(utc.year, utc.month, utc.day);
  }

  final int year;
  final int month;
  final int day;

  /// Returns the date, or null if it does not exist (such as 31 April).
  static CalendarDate? tryCreate(int year, int month, int day) =>
      isValid(year, month, day) ? CalendarDate._(year, month, day) : null;

  /// Parses the `yyyy-mm-dd` form written by [toIso]. Anything else,
  /// including non-strings from damaged JSON, gives null.
  static CalendarDate? tryParse(Object? text) {
    if (text is! String) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text.trim());
    if (match == null) return null;
    return tryCreate(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  static bool isLeapYear(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  static int daysInMonth(int year, int month) {
    const lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (month == 2 && isLeapYear(year)) return 29;
    return lengths[month - 1];
  }

  static bool isValid(int year, int month, int day) =>
      year >= 1 &&
      year <= 9999 &&
      month >= 1 &&
      month <= 12 &&
      day >= 1 &&
      day <= daysInMonth(year, month);

  /// Days since 1970-01-01.
  int get epochDay =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// 1 is Monday and 7 is Sunday, as with [DateTime.weekday].
  int get weekday => DateTime.utc(year, month, day).weekday;

  CalendarDate addDays(int days) => CalendarDate.fromEpochDay(epochDay + days);

  /// Adds calendar months, clamping the day to the end of the target month
  /// (31 January plus one month is 28 or 29 February).
  CalendarDate addMonths(int months) {
    final total = year * 12 + (month - 1) + months;
    final newYear = total ~/ 12;
    final newMonth = total % 12 + 1;
    final maxDay = daysInMonth(newYear, newMonth);
    return CalendarDate._(newYear, newMonth, day > maxDay ? maxDay : day);
  }

  CalendarDate addYears(int years) => addMonths(years * 12);

  /// Positive when [other] is later than this date.
  int daysUntil(CalendarDate other) => other.epochDay - epochDay;

  CalendarDate get startOfMonth => CalendarDate._(year, month, 1);

  CalendarDate get endOfMonth =>
      CalendarDate._(year, month, daysInMonth(year, month));

  bool isBefore(CalendarDate other) => compareTo(other) < 0;

  bool isAfter(CalendarDate other) => compareTo(other) > 0;

  bool operator <(CalendarDate other) => compareTo(other) < 0;

  bool operator <=(CalendarDate other) => compareTo(other) <= 0;

  bool operator >(CalendarDate other) => compareTo(other) > 0;

  bool operator >=(CalendarDate other) => compareTo(other) >= 0;

  /// Local wall-clock time on this day.
  DateTime atTime(int hour, int minute) =>
      DateTime(year, month, day, hour, minute);

  /// Midnight at the start of this day in local time.
  DateTime toDateTime() => DateTime(year, month, day);

  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  static CalendarDate min(CalendarDate a, CalendarDate b) => a <= b ? a : b;

  static CalendarDate max(CalendarDate a, CalendarDate b) => a >= b ? a : b;

  @override
  int compareTo(CalendarDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}
