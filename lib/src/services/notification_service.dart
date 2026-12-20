import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/digest.dart';

/// Sends the daily digest. The real one posts Android notifications; tests
/// use a fake.
abstract class DigestNotifier {
  Future<void> initialize();

  /// Whether the system currently lets the app post notifications.
  Future<bool> notificationsAllowed();

  /// Shows the system prompt where it exists. Returns whether allowed.
  Future<bool> requestPermission();

  /// Cancels every digest not yet shown and schedules [digests] instead.
  Future<void> replaceSchedule(List<ScheduledDigest> digests);

  /// Posts a digest right away.
  Future<void> showNow({
    required String title,
    required String summary,
    required List<String> lines,
  });
}

class LocalDigestNotifier implements DigestNotifier {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;

  static const String _channelId = 'daily_digest';
  static const String _channelName = 'Daily digest';
  static const String _channelDescription =
      'One message a day listing what is about to expire.';
  static const int _immediateId = 1;
  static const Color _accent = Color(0xFF2F6B4F);

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_shelflife'),
      ),
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<bool> notificationsAllowed() async {
    await initialize();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  NotificationDetails _details(String title, List<String> lines) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        color: _accent,
        ticker: title,
        styleInformation: BigTextStyleInformation(
          lines.join('\n'),
          contentTitle: title,
        ),
      ),
    );
  }

  /// Exact alarms where they need no special permission, inexact ones
  /// elsewhere. Up to Android 11 an inexact alarm may fire up to three
  /// quarters of its lead time late, which for a digest planned weeks ahead
  /// would be days, but exact alarms are free there. From Android 12 exact
  /// alarms need a permission, and inexact ones fire within an hour of their
  /// time, which is fine for a daily digest.
  Future<AndroidScheduleMode> _scheduleMode() async {
    try {
      final exact = await _android?.canScheduleExactNotifications() ?? false;
      return exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } on Exception {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  @override
  Future<void> replaceSchedule(List<ScheduledDigest> digests) async {
    await initialize();
    await _plugin.cancelAllPendingNotifications();
    final mode = await _scheduleMode();
    final now = DateTime.now();
    for (final scheduled in digests) {
      if (!scheduled.fireAt.isAfter(now)) continue;
      final digest = scheduled.digest;
      await _plugin.zonedSchedule(
        id: scheduled.id,
        // An absolute instant, so no time zone database is needed. Plans
        // are rebuilt whenever the app opens, which also follows the user
        // across time zones.
        scheduledDate: tz.TZDateTime.from(scheduled.fireAt.toUtc(), tz.UTC),
        notificationDetails: _details(digest.title, digest.lines),
        androidScheduleMode: mode,
        title: digest.title,
        body: digest.summary,
        payload: 'digest:${digest.day.toIso()}',
      );
    }
  }

  @override
  Future<void> showNow({
    required String title,
    required String summary,
    required List<String> lines,
  }) async {
    await initialize();
    await _plugin.show(
      id: _immediateId,
      title: title,
      body: summary,
      notificationDetails: _details(title, lines),
      payload: 'digest:now',
    );
  }
}

/// Records calls instead of posting notifications.
class FakeDigestNotifier implements DigestNotifier {
  bool allowed = true;
  List<ScheduledDigest> scheduled = const [];
  final List<String> shown = [];
  int replaceCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> replaceSchedule(List<ScheduledDigest> digests) async {
    replaceCount++;
    scheduled = List.of(digests);
  }

  @override
  Future<void> showNow({
    required String title,
    required String summary,
    required List<String> lines,
  }) async {
    shown.add(title);
  }
}
