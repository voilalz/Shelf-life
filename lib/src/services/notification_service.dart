import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/digest.dart';
import '../domain/settings.dart';
import '../l10n/strings.dart';

/// Sends the daily digest. The real one posts Android notifications; tests
/// use a fake.
abstract class DigestNotifier {
  Future<void> initialize();

  /// Whether the system currently lets the app post notifications.
  Future<bool> notificationsAllowed();

  /// Shows the system prompt where it exists. Returns whether allowed.
  Future<bool> requestPermission();

  /// Cancels every digest not yet shown and schedules [digests] instead,
  /// worded with [strings]. A scheduled notification keeps the words it
  /// was given, so the schedule is replaced when the language changes.
  Future<void> replaceSchedule(
    List<ScheduledDigest> digests,
    ShelfStrings strings,
  );

  /// Posts a message right away. [strings] names the notification channel.
  Future<void> showNow({
    required ShelfStrings strings,
    required String title,
    required String summary,
    required List<String> lines,
  });
}

class LocalDigestNotifier implements DigestNotifier {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;

  /// The language the channel was last named in during this run.
  AppLanguage? _channelLanguage;

  static const String _channelId = 'daily_digest';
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
  }

  /// Creates the digest channel, or renames it in the system settings after
  /// a language change. For a channel that already exists Android only
  /// takes the new name and description, and keeps what the user chose for
  /// it, such as its sound.
  Future<void> _nameChannel(ShelfStrings strings) async {
    if (_channelLanguage == strings.language) return;
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        strings.digestChannelName,
        description: strings.digestChannelDescription,
        importance: Importance.high,
      ),
    );
    _channelLanguage = strings.language;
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

  NotificationDetails _details(
    String title,
    List<String> lines,
    ShelfStrings strings,
  ) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        strings.digestChannelName,
        channelDescription: strings.digestChannelDescription,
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
  Future<void> replaceSchedule(
    List<ScheduledDigest> digests,
    ShelfStrings strings,
  ) async {
    await initialize();
    await _nameChannel(strings);
    await _plugin.cancelAllPendingNotifications();
    final mode = await _scheduleMode();
    final now = DateTime.now();
    for (final scheduled in digests) {
      if (!scheduled.fireAt.isAfter(now)) continue;
      final digest = scheduled.digest;
      final title = strings.digestTitle(digest);
      await _plugin.zonedSchedule(
        id: scheduled.id,
        // An absolute instant, so no time zone database is needed. Plans
        // are rebuilt whenever the app opens, which also follows the user
        // across time zones.
        scheduledDate: tz.TZDateTime.from(scheduled.fireAt.toUtc(), tz.UTC),
        notificationDetails: _details(
          title,
          strings.digestLines(digest),
          strings,
        ),
        androidScheduleMode: mode,
        title: title,
        body: strings.digestSummary(digest),
        payload: 'digest:${digest.day.toIso()}',
      );
    }
  }

  @override
  Future<void> showNow({
    required ShelfStrings strings,
    required String title,
    required String summary,
    required List<String> lines,
  }) async {
    await initialize();
    await _nameChannel(strings);
    await _plugin.show(
      id: _immediateId,
      title: title,
      body: summary,
      notificationDetails: _details(title, lines, strings),
      payload: 'digest:now',
    );
  }
}

/// Records calls instead of posting notifications.
class FakeDigestNotifier implements DigestNotifier {
  bool allowed = true;
  List<ScheduledDigest> scheduled = const [];

  /// The language of the latest schedule, and its titles as they would
  /// show.
  AppLanguage? scheduledLanguage;
  List<String> scheduledTitles = const [];
  final List<String> shown = [];
  int replaceCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> replaceSchedule(
    List<ScheduledDigest> digests,
    ShelfStrings strings,
  ) async {
    replaceCount++;
    scheduled = List.of(digests);
    scheduledLanguage = strings.language;
    scheduledTitles = [
      for (final digest in digests) strings.digestTitle(digest.digest),
    ];
  }

  @override
  Future<void> showNow({
    required ShelfStrings strings,
    required String title,
    required String summary,
    required List<String> lines,
  }) async {
    shown.add(title);
  }
}
