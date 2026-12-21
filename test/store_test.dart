import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_life/src/data/shelf_store.dart';
import 'package:shelf_life/src/domain/calendar_date.dart';
import 'package:shelf_life/src/domain/item.dart';
import 'package:shelf_life/src/domain/label_rule.dart';
import 'package:shelf_life/src/domain/settings.dart';
import 'package:shelf_life/src/l10n/strings.dart';
import 'package:shelf_life/src/services/notification_service.dart';
import 'package:shelf_life/src/state/shelf_controller.dart';

final now = DateTime(2026, 12, 20, 10);
final today = CalendarDate(2026, 12, 20);

ShelfItem milk() => ShelfItem.create(name: 'Milk', now: now, spot: StorageSpot.fridge).copyWith(
  rules: [PrintedDateRule(kind: DateKind.useBy, date: today.addDays(2))],
);

void main() {
  group('ShelfCodec', () {
    test('round-trips items and settings', () {
      const settings = AppSettings(leadDays: 4, dateOrder: DateOrder.monthFirst);
      final text = ShelfCodec.encode([milk()], settings, savedAt: now);
      final snapshot = ShelfCodec.decode(text);
      expect(snapshot.items.single.name, 'Milk');
      expect(snapshot.items.single.rules, milk().rules);
      expect(snapshot.settings, settings);
    });

    test('rejects files that are not Shelf-life backups', () {
      expect(() => ShelfCodec.decode('not json'), throwsFormatException);
      expect(() => ShelfCodec.decode('{"app": "other"}'), throwsFormatException);
      expect(
        () => ShelfCodec.decode('{"app": "shelf-life", "format": 99}'),
        throwsFormatException,
      );
    });

    test('says why a backup was rejected, so it can be shown in any language', () {
      Matcher fails(BackupProblem problem) => throwsA(
        isA<BackupFormatException>().having((e) => e.problem, 'problem', problem),
      );
      expect(() => ShelfCodec.decode('not json'), fails(BackupProblem.notJson));
      expect(() => ShelfCodec.decode('{"app": "other"}'), fails(BackupProblem.notShelfLife));
      expect(
        () => ShelfCodec.decode('{"app": "shelf-life", "format": 99}'),
        fails(BackupProblem.newerVersion),
      );
    });

    test('keeps the language, and files from before it follow the phone', () {
      const settings = AppSettings(language: AppLanguage.zh);
      final snapshot = ShelfCodec.decode(ShelfCodec.encode([], settings, savedAt: now));
      expect(snapshot.settings, settings);
      final older = ShelfCodec.decode(
        '{"app": "shelf-life", "format": 1, "settings": {"leadDays": 3}, "items": []}',
      );
      expect(older.settings?.leadDays, 3);
      expect(older.settings?.language, AppLanguage.system);
    });

    test('skips damaged items instead of failing', () {
      final snapshot = ShelfCodec.decode(
        '{"app": "shelf-life", "format": 1, "items": [{"id": 3}, '
        '{"id": "a", "name": "Jam", "purchasedOn": "2026-12-01", '
        '"createdAt": "2026-12-01T10:00:00.000Z"}]}',
      );
      expect(snapshot.items.single.name, 'Jam');
      expect(snapshot.settings, isNull);
    });

    test('merging keeps the most recently edited copy', () {
      final original = milk();
      final newer = original.copyWith(name: 'Oat milk', updatedAt: now.add(const Duration(hours: 1)));
      final other = ShelfItem.create(name: 'Eggs', now: now);
      final merged = ShelfCodec.merge([original], [newer, other]);
      expect(merged.added, 1);
      expect(merged.updated, 1);
      expect(merged.items.map((i) => i.name), containsAll(['Oat milk', 'Eggs']));
    });
  });

  group('FileShelfStore', () {
    late Directory directory;

    setUp(() => directory = Directory.systemTemp.createTempSync('shelf_store_test'));

    tearDown(() => directory.deleteSync(recursive: true));

    test('saves and loads the shelf', () async {
      final store = FileShelfStore(File('${directory.path}/shelf.json'));
      expect((await store.load()).items, isEmpty);
      await store.save([milk()], const AppSettings(leadDays: 5));
      final reloaded = await FileShelfStore(File('${directory.path}/shelf.json')).load();
      expect(reloaded.items.single.name, 'Milk');
      expect(reloaded.settings?.leadDays, 5);
    });

    test('sets a damaged file aside and starts over', () async {
      final file = File('${directory.path}/shelf.json')..writeAsStringSync('{broken');
      final store = FileShelfStore(file);
      expect((await store.load()).items, isEmpty);
      expect(store.setAsideFileName, startsWith('shelf.json.damaged-'));
      expect(
        const EnglishStrings().recoveryNotice(store.setAsideFileName!),
        contains('could not be read'),
      );
      expect(
        directory.listSync().whereType<File>().any((f) => f.path.contains('damaged')),
        isTrue,
      );
    });
  });

  group('ShelfController', () {
    late MemoryShelfStore store;
    late FakeDigestNotifier notifier;
    late ShelfController controller;

    setUp(() async {
      store = MemoryShelfStore();
      notifier = FakeDigestNotifier();
      controller = ShelfController(store: store, notifier: notifier, clock: () => now);
      await controller.load(defaultDateOrder: DateOrder.yearFirst);
    });

    test('first run takes the date order from the locale', () {
      expect(controller.settings.dateOrder, DateOrder.yearFirst);
    });

    test('saving an item persists it and schedules its digests', () async {
      await controller.saveItem(milk());
      await controller.refreshDigests();
      expect(store.snapshot.items.single.name, 'Milk');
      expect(notifier.scheduled, isNotEmpty);
      expect(notifier.scheduled.first.digest.day, today.addDays(1));
      expect(controller.plannedDigests, hasLength(notifier.scheduled.length));
    });

    test('closing an item can be undone', () async {
      final item = milk();
      await controller.saveItem(item);
      final previous = await controller.closeItem(item.id, ItemStatus.used);
      expect(controller.activeItems, isEmpty);
      expect(controller.historyItems.single.status, ItemStatus.used);
      await controller.restoreItem(previous!);
      expect(controller.activeItems.single.id, item.id);
    });

    test('marking opened applies the after-opening rule', () async {
      final item = milk().copyWith(
        rules: [
          PrintedDateRule(kind: DateKind.bestBefore, date: today.addDays(30)),
          const AfterOpeningRule(duration: ShelfDuration.days(3)),
        ],
      );
      await controller.saveItem(item);
      await controller.markOpened(item.id, today);
      final updated = controller.itemById(item.id)!;
      expect(controller.effectiveDateOf(updated).date, today.addDays(3));
    });

    test('a backup restores into an empty shelf', () async {
      await controller.saveItem(milk());
      final backup = controller.exportBackup();
      final fresh = ShelfController(store: MemoryShelfStore(), notifier: FakeDigestNotifier(), clock: () => now);
      await fresh.load();
      final summary = await fresh.importBackup(backup);
      expect(summary.added, 1);
      expect(fresh.activeItems.single.name, 'Milk');
      await expectLater(fresh.importBackup('{}'), throwsFormatException);
    });

    test('a test digest is sent even when nothing is due', () async {
      await controller.sendTestDigest();
      expect(notifier.shown.single, startsWith('Nothing expires'));
    });

    test('the language follows the phone until one is picked', () async {
      final phone = ShelfController(
        store: MemoryShelfStore(),
        notifier: FakeDigestNotifier(),
        clock: () => now,
        systemLanguage: AppLanguage.ja,
      );
      await phone.load();
      expect(phone.settings.language, AppLanguage.system);
      expect(phone.displayLanguage, AppLanguage.ja);
      phone.systemLanguageChanged(AppLanguage.fr);
      expect(phone.displayLanguage, AppLanguage.fr);
      await phone.setLanguage(AppLanguage.zh);
      phone.systemLanguageChanged(AppLanguage.en);
      expect(phone.displayLanguage, AppLanguage.zh);
      expect(phone.strings.language, AppLanguage.zh);
    });

    test('changing the language rewords the scheduled digests', () async {
      await controller.saveItem(milk());
      await controller.refreshDigests();
      expect(notifier.scheduledLanguage, AppLanguage.en);
      expect(notifier.scheduledTitles.first, 'Milk expires tomorrow');

      await controller.setLanguage(AppLanguage.fr);
      await controller.refreshDigests();
      expect(store.snapshot.settings?.language, AppLanguage.fr);
      expect(notifier.scheduledLanguage, AppLanguage.fr);
      expect(notifier.scheduledTitles.first, 'Milk expire demain');
    });

    test('a new phone language rewords digests only while following it', () async {
      await controller.saveItem(milk());
      await controller.refreshDigests();
      controller.systemLanguageChanged(AppLanguage.ja);
      await controller.refreshDigests();
      expect(notifier.scheduledTitles.first, 'Milkの期限は明日です');

      await controller.setLanguage(AppLanguage.en);
      await controller.refreshDigests();
      final count = notifier.replaceCount;
      controller.systemLanguageChanged(AppLanguage.zh);
      await controller.refreshDigests();
      expect(notifier.scheduledTitles.first, 'Milk expires tomorrow');
      expect(notifier.replaceCount, count + 1);
    });

    test('restoring a backup keeps the language of this phone', () async {
      await controller.setLanguage(AppLanguage.ja);
      final backup = ShelfCodec.encode(
        [milk()],
        const AppSettings(leadDays: 5, language: AppLanguage.fr),
        savedAt: now,
      );
      await controller.importBackup(backup, replace: true);
      expect(controller.settings.leadDays, 5);
      expect(controller.settings.language, AppLanguage.ja);
    });

    test('a test digest is worded in the app language', () async {
      await controller.setLanguage(AppLanguage.zh);
      await controller.sendTestDigest();
      expect(notifier.shown.single, '未来2天内没有物品到期');
    });
  });
}
