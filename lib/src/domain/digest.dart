import 'calendar_date.dart';
import 'date_text.dart';
import 'effective_date.dart';
import 'item.dart';
import 'settings.dart';

/// One item as it appears in a digest.
class DigestEntry {
  const DigestEntry({
    required this.item,
    required this.effectiveDate,
    required this.daysLeft,
  });

  final ShelfItem item;
  final CalendarDate effectiveDate;

  /// Days from the digest's day to the effective date; negative once lapsed.
  final int daysLeft;
}

/// What one day's notification says.
class DailyDigest {
  const DailyDigest({
    required this.day,
    required this.dueToday,
    required this.dueSoon,
    required this.lapsed,
    required this.olderExpiredCount,
  });

  final CalendarDate day;

  /// Last good day is [day].
  final List<DigestEntry> dueToday;

  /// Last good day falls within the item's warning window after [day].
  final List<DigestEntry> dueSoon;

  /// Last good day was the day before [day], reported once.
  final List<DigestEntry> lapsed;

  /// Items that lapsed earlier and are still on the shelf. They are counted
  /// in a digest that is sent anyway, but never cause one on their own.
  final int olderExpiredCount;

  /// True when nothing new needs attention, so no notification is sent.
  bool get isEmpty => dueToday.isEmpty && dueSoon.isEmpty && lapsed.isEmpty;

  int get itemCount => dueToday.length + dueSoon.length + lapsed.length;

  List<DigestEntry> get allEntries => [...lapsed, ...dueToday, ...dueSoon];

  String get title {
    if (dueToday.isNotEmpty) {
      return dueToday.length == 1
          ? '${dueToday.first.item.name} expires today'
          : '${dueToday.length} items expire today';
    }
    if (dueSoon.isNotEmpty) {
      if (dueSoon.length == 1) {
        final entry = dueSoon.first;
        return '${entry.item.name} expires ${DateText.relative(entry.effectiveDate, day)}';
      }
      return '${dueSoon.length} items expire soon';
    }
    if (lapsed.length == 1) return '${lapsed.first.item.name} expired yesterday';
    return '${lapsed.length} items expired yesterday';
  }

  /// One line for the collapsed notification, grouped by day:
  /// "Today: Milk · Tomorrow: Ham, Eggs · Fri: Spinach".
  String get summary {
    final groups = <String, List<String>>{};
    for (final entry in allEntries) {
      final label = entry.daysLeft < 0
          ? 'Expired'
          : DateText.digestDay(entry.effectiveDate, day);
      groups.putIfAbsent(label, () => []).add(entry.item.name);
    }
    final parts = [
      for (final group in groups.entries) '${group.key}: ${group.value.join(', ')}',
    ];
    if (olderExpiredCount > 0) {
      parts.add('$olderExpiredCount already expired');
    }
    return parts.join(' · ');
  }

  /// One line per item for the expanded notification.
  List<String> get lines => [
    for (final entry in allEntries)
      '${entry.daysLeft < 0 ? 'Expired yesterday' : DateText.digestDay(entry.effectiveDate, day)} · ${entry.item.name}',
    if (olderExpiredCount > 0)
      '$olderExpiredCount more already expired - check your shelf',
  ];
}

/// A digest with the moment it should be shown.
class ScheduledDigest {
  const ScheduledDigest({required this.id, required this.fireAt, required this.digest});

  /// Stable per day (yyyymmdd), so rescheduling replaces rather than piles up.
  final int id;

  /// Local wall-clock time.
  final DateTime fireAt;
  final DailyDigest digest;
}

abstract final class DigestPlanner {
  /// How far ahead digests are scheduled. The plan is rebuilt every time the
  /// app starts or anything changes, so this only matters if the app is not
  /// opened for weeks.
  static const int horizonDays = 45;

  /// Builds the digest for [day] from the items as they are now.
  static DailyDigest build(
    Iterable<ShelfItem> items,
    CalendarDate day,
    AppSettings settings,
  ) {
    final dueToday = <DigestEntry>[];
    final dueSoon = <DigestEntry>[];
    final lapsed = <DigestEntry>[];
    var olderExpired = 0;
    for (final item in items) {
      if (!item.isActive) continue;
      final date = ExpiryEngine.evaluate(item).date;
      if (date == null) continue;
      final daysLeft = day.daysUntil(date);
      final lead = item.leadDays ?? settings.leadDays;
      final entry = DigestEntry(item: item, effectiveDate: date, daysLeft: daysLeft);
      if (daysLeft == 0) {
        dueToday.add(entry);
      } else if (daysLeft > 0 && daysLeft <= lead) {
        dueSoon.add(entry);
      } else if (daysLeft == -1) {
        lapsed.add(entry);
      } else if (daysLeft < -1) {
        olderExpired++;
      }
    }
    int byDate(DigestEntry a, DigestEntry b) {
      final order = a.effectiveDate.compareTo(b.effectiveDate);
      return order != 0 ? order : a.item.name.toLowerCase().compareTo(b.item.name.toLowerCase());
    }

    dueToday.sort(byDate);
    dueSoon.sort(byDate);
    lapsed.sort(byDate);
    return DailyDigest(
      day: day,
      dueToday: dueToday,
      dueSoon: dueSoon,
      lapsed: lapsed,
      olderExpiredCount: olderExpired,
    );
  }

  /// Every digest worth sending from [now] on: at most one per day, and
  /// only on days when something is about to lapse or just did.
  static List<ScheduledDigest> plan(
    Iterable<ShelfItem> items,
    AppSettings settings,
    DateTime now, {
    int horizon = horizonDays,
  }) {
    if (!settings.digestEnabled) return const [];
    final active = items.where((item) => item.isActive).toList();
    if (active.isEmpty) return const [];
    final today = CalendarDate.fromDateTime(now);
    final result = <ScheduledDigest>[];
    for (var offset = 0; offset <= horizon; offset++) {
      final day = today.addDays(offset);
      final fireAt = day.atTime(settings.digestHour, settings.digestMinute);
      if (!fireAt.isAfter(now)) continue;
      final digest = build(active, day, settings);
      if (digest.isEmpty) continue;
      result.add(
        ScheduledDigest(id: idFor(day), fireAt: fireAt, digest: digest),
      );
    }
    return result;
  }

  static int idFor(CalendarDate day) => day.year * 10000 + day.month * 100 + day.day;
}
