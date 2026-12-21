import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/shelf_store.dart';
import '../domain/calendar_date.dart';
import '../domain/digest.dart';
import '../domain/effective_date.dart';
import '../domain/item.dart';
import '../domain/settings.dart';
import '../l10n/strings.dart';
import '../services/notification_service.dart';

/// The result of importing a backup.
class ImportSummary {
  const ImportSummary({required this.added, required this.updated});

  final int added;
  final int updated;
}

/// Holds the shelf, saves every change, and keeps the digest schedule in
/// step with it.
class ShelfController extends ChangeNotifier {
  /// [systemLanguage] is the phone's language as far as the app has it,
  /// used while the language setting follows the phone.
  ShelfController({
    required this.store,
    required this.notifier,
    DateTime Function()? clock,
    AppLanguage systemLanguage = AppLanguage.en,
  }) : assert(systemLanguage != AppLanguage.system),
       _clock = clock ?? DateTime.now,
       _systemLanguage = systemLanguage;

  final ShelfStore store;
  final DigestNotifier notifier;
  final DateTime Function() _clock;
  AppLanguage _systemLanguage;

  List<ShelfItem> _items = const [];
  AppSettings _settings = const AppSettings();
  bool _loaded = false;
  bool? _notificationsAllowed;
  String? _scheduleError;
  List<ScheduledDigest> _plan = const [];
  Future<void>? _refreshing;
  bool _refreshAgain = false;

  bool get isLoaded => _loaded;

  AppSettings get settings => _settings;

  /// The phone's language, as far as the app is translated into it.
  AppLanguage get systemLanguage => _systemLanguage;

  /// The language the app is shown in: the one picked in Settings, or the
  /// phone's. Never [AppLanguage.system].
  AppLanguage get displayLanguage {
    final chosen = _settings.language;
    return chosen == AppLanguage.system ? _systemLanguage : chosen;
  }

  /// The app's words in [displayLanguage], for text made away from the
  /// screens, such as notifications.
  ShelfStrings get strings => stringsFor(displayLanguage);

  DateTime now() => _clock();

  CalendarDate get today => CalendarDate.fromDateTime(_clock());

  List<ShelfItem> get allItems => List.unmodifiable(_items);

  List<ShelfItem> get activeItems =>
      _items.where((item) => item.isActive).toList();

  /// Used and discarded items, most recent first.
  List<ShelfItem> get historyItems {
    final closed = _items.where((item) => !item.isActive).toList();
    closed.sort(
      (a, b) => (b.closedOn ?? b.updatedAt).compareTo(a.closedOn ?? a.updatedAt),
    );
    return closed;
  }

  /// Null until checked.
  bool? get notificationsAllowed => _notificationsAllowed;

  /// Why the last attempt to schedule digests failed, if it did.
  String? get scheduleError => _scheduleError;

  /// The name a damaged shelf file was set aside under, if [load] found
  /// one.
  String? get setAsideFileName => store.setAsideFileName;

  /// Digests that will be sent, soonest first.
  List<ScheduledDigest> get plannedDigests => _plan;

  ShelfItem? itemById(String id) {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  EffectiveDate effectiveDateOf(ShelfItem item) => ExpiryEngine.evaluate(item);

  int leadDaysFor(ShelfItem item) => item.leadDays ?? _settings.leadDays;

  Urgency urgencyOf(ShelfItem item) => UrgencyRules.classify(
    ExpiryEngine.evaluate(item),
    today,
    leadDaysFor(item),
  );

  /// Reads the saved shelf. [defaultDateOrder] applies on first run only.
  Future<void> load({DateOrder defaultDateOrder = DateOrder.dayFirst}) async {
    final snapshot = await store.load();
    _items = List.of(snapshot.items);
    _settings = snapshot.settings ?? AppSettings(dateOrder: defaultDateOrder);
    _loaded = true;
    notifyListeners();
    await refreshDigests();
  }

  /// Rebuilds the digest plan and reschedules notifications. Calls made
  /// while one is running are folded into a single extra run.
  Future<void> refreshDigests() {
    final running = _refreshing;
    if (running != null) {
      _refreshAgain = true;
      return running;
    }
    final future = _runRefresh();
    _refreshing = future;
    return future;
  }

  Future<void> _runRefresh() async {
    try {
      do {
        _refreshAgain = false;
        await _refreshOnce();
      } while (_refreshAgain);
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _refreshOnce() async {
    _plan = DigestPlanner.plan(_items, _settings, _clock());
    try {
      await notifier.initialize();
      _notificationsAllowed = await notifier.notificationsAllowed();
      await notifier.replaceSchedule(_plan, strings);
      _scheduleError = null;
    } catch (error) {
      _scheduleError = '$error';
    }
    notifyListeners();
  }

  /// Called when the app comes back to the foreground: the day may have
  /// changed and the user may have changed notification permission.
  void onResumed() {
    notifyListeners();
    unawaited(refreshDigests());
  }

  /// Called when the phone's languages change. While the app follows the
  /// phone, the scheduled digests are reworded to match.
  void systemLanguageChanged(AppLanguage language) {
    assert(language != AppLanguage.system);
    if (language == _systemLanguage) return;
    final before = displayLanguage;
    _systemLanguage = language;
    notifyListeners();
    if (displayLanguage != before) unawaited(refreshDigests());
  }

  Future<void> _commit(List<ShelfItem> items) async {
    _items = items;
    notifyListeners();
    await store.save(_items, _settings);
    unawaited(refreshDigests());
  }

  /// Adds [item], or replaces the item with the same id.
  Future<void> saveItem(ShelfItem item) {
    final stamped = item.copyWith(updatedAt: _clock());
    final items = List.of(_items);
    final index = items.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) {
      items[index] = stamped;
    } else {
      items.add(stamped);
    }
    return _commit(items);
  }

  /// Marks an item used or discarded. Returns the item as it was, for undo.
  Future<ShelfItem?> closeItem(String id, ItemStatus status) async {
    final item = itemById(id);
    if (item == null) return null;
    await saveItem(item.copyWith(status: status, closedOn: _clock()));
    return item;
  }

  /// Puts an item back on the shelf.
  Future<void> reopenItem(String id) async {
    final item = itemById(id);
    if (item == null) return;
    await saveItem(item.copyWith(status: ItemStatus.active, closedOn: null));
  }

  Future<void> restoreItem(ShelfItem previous) => saveItem(previous);

  Future<void> markOpened(String id, CalendarDate day) async {
    final item = itemById(id);
    if (item == null) return;
    await saveItem(item.copyWith(openedOn: day));
  }

  Future<void> deleteItem(String id) =>
      _commit(_items.where((item) => item.id != id).toList());

  Future<void> clearHistory() => _commit(activeItems);

  Future<void> updateSettings(AppSettings settings) async {
    _settings = settings;
    notifyListeners();
    await store.save(_items, _settings);
    unawaited(refreshDigests());
  }

  /// Shows the app in [language], or the phone's language for
  /// [AppLanguage.system]. Digests already scheduled are reworded.
  Future<void> setLanguage(AppLanguage language) =>
      updateSettings(_settings.copyWith(language: language));

  Future<bool> requestNotificationPermission() async {
    try {
      final allowed = await notifier.requestPermission();
      _notificationsAllowed = allowed;
      notifyListeners();
      if (allowed) unawaited(refreshDigests());
      return allowed;
    } catch (error) {
      _scheduleError = '$error';
      notifyListeners();
      return false;
    }
  }

  /// Today's digest as it would be sent now.
  DailyDigest todaysDigest() => DigestPlanner.build(_items, today, _settings);

  /// Posts a digest immediately. When nothing is due it posts a short note
  /// instead, so the user can still see that notifications work.
  Future<void> sendTestDigest() async {
    final words = strings;
    final digest = todaysDigest();
    if (digest.isEmpty) {
      await notifier.showNow(
        strings: words,
        title: words.testDigestNothingTitle(_settings.leadDays),
        summary: words.testDigestNothingBody,
        lines: [words.testDigestNothingBody],
      );
      return;
    }
    await notifier.showNow(
      strings: words,
      title: words.digestTitle(digest),
      summary: words.digestSummary(digest),
      lines: words.digestLines(digest),
    );
  }

  String exportBackup() =>
      ShelfCodec.encode(_items, _settings, savedAt: _clock());

  /// Imports a backup made by [exportBackup]. With [replace] the current
  /// shelf is swapped for the backup; otherwise the two are merged.
  /// Throws a [BackupFormatException] for files that are not Shelf-life
  /// backups.
  ///
  /// The language stays as it is: it is how this phone's user reads the
  /// app, not part of the shelf, and a backup from another phone or an
  /// older version would otherwise switch it.
  Future<ImportSummary> importBackup(String text, {bool replace = false}) async {
    final snapshot = ShelfCodec.decode(text);
    if (replace) {
      final restored = snapshot.settings;
      if (restored != null) {
        _settings = restored.copyWith(language: _settings.language);
      }
      await _commit(List.of(snapshot.items));
      return ImportSummary(added: snapshot.items.length, updated: 0);
    }
    final merged = ShelfCodec.merge(_items, snapshot.items);
    await _commit(merged.items);
    return ImportSummary(added: merged.added, updated: merged.updated);
  }
}
