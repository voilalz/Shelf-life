import 'calendar_date.dart';

/// Plain English date wording shared by the screens and the digest text.
abstract final class DateText {
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];

  static String monthName(int month) => _months[month - 1];

  static String weekdayName(CalendarDate date) => _weekdays[date.weekday - 1];

  /// "Dec 28", with the year added when it is not [today]'s year.
  static String short(CalendarDate date, {CalendarDate? today}) {
    final base = '${monthName(date.month)} ${date.day}';
    if (today != null && today.year == date.year) return base;
    return '$base, ${date.year}';
  }

  /// "Mon, Dec 28", with the year when it is not [today]'s year.
  static String withWeekday(CalendarDate date, {CalendarDate? today}) =>
      '${weekdayName(date)}, ${short(date, today: today)}';

  /// "Mar 2027", for month-only dates.
  static String monthYear(CalendarDate date) =>
      '${monthName(date.month)} ${date.year}';

  /// "today", "tomorrow", "in 3 days", "yesterday", "5 days ago",
  /// "in 4 months".
  static String relative(CalendarDate date, CalendarDate today) {
    final days = today.daysUntil(date);
    if (days == 0) return 'today';
    if (days == 1) return 'tomorrow';
    if (days == -1) return 'yesterday';
    final magnitude = days.abs();
    final String span;
    if (magnitude < 60) {
      span = '$magnitude days';
    } else if (magnitude < 730) {
      final months = (magnitude / 30.4).round();
      span = '$months months';
    } else {
      final years = (magnitude / 365.25).round();
      span = '$years years';
    }
    return days > 0 ? 'in $span' : '$span ago';
  }

  /// How a day is named in a digest line: "Today", "Tomorrow", "Fri" for
  /// the coming week, then "Dec 28".
  static String digestDay(CalendarDate date, CalendarDate today) {
    final days = today.daysUntil(date);
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    if (days == -1) return 'Yesterday';
    if (days > 1 && days < 7) return weekdayName(date);
    return short(date, today: today);
  }

  /// "08:05" in 24-hour time.
  static String clock(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}
