import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_life/src/domain/calendar_date.dart';
import 'package:shelf_life/src/domain/effective_date.dart';
import 'package:shelf_life/src/domain/item.dart';
import 'package:shelf_life/src/domain/label_rule.dart';

final now = DateTime(2026, 12, 20, 10);
final today = CalendarDate(2026, 12, 20);

ShelfItem item(List<LabelRule> rules, {CalendarDate? opened, CalendarDate? override}) =>
    ShelfItem.create(name: 'Test', now: now).copyWith(
      rules: rules,
      openedOn: opened,
      overrideDate: override,
    );

void main() {
  group('CalendarDate', () {
    test('adds months and clamps to the end of the month', () {
      expect(CalendarDate(2027, 1, 31).addMonths(1), CalendarDate(2027, 2, 28));
      expect(CalendarDate(2028, 1, 31).addMonths(1), CalendarDate(2028, 2, 29));
      expect(CalendarDate(2026, 12, 15).addMonths(2), CalendarDate(2027, 2, 15));
      expect(CalendarDate(2026, 6, 1).addYears(1), CalendarDate(2027, 6, 1));
    });

    test('counts days across years and months', () {
      expect(CalendarDate(2026, 12, 20).daysUntil(CalendarDate(2027, 1, 3)), 14);
      expect(CalendarDate(2026, 12, 20).addDays(-20), CalendarDate(2026, 11, 30));
      expect(CalendarDate(2026, 12, 20).weekday, DateTime.sunday);
    });

    test('rejects impossible dates and round-trips ISO text', () {
      expect(CalendarDate.tryCreate(2027, 2, 29), isNull);
      expect(CalendarDate.tryCreate(2026, 4, 31), isNull);
      expect(() => CalendarDate(2026, 13, 1), throwsArgumentError);
      expect(CalendarDate.tryParse('2026-12-20'), today);
      expect(CalendarDate.tryParse(20261220), isNull);
      expect(today.toIso(), '2026-12-20');
    });
  });

  test('the earliest rule wins once the item is opened', () {
    final rules = [
      PrintedDateRule(kind: DateKind.bestBefore, date: CalendarDate(2027, 3, 12)),
      const AfterOpeningRule(duration: ShelfDuration.days(5)),
    ];
    final sealed = ExpiryEngine.evaluate(item(rules));
    expect(sealed.date, CalendarDate(2027, 3, 12));
    expect(sealed.waitingForOpening, hasLength(1));

    final opened = ExpiryEngine.evaluate(item(rules, opened: today));
    expect(opened.date, CalendarDate(2026, 12, 25));
    expect(opened.deciding?.rule, isA<AfterOpeningRule>());
  });

  test('production date plus shelf life counts the production day as day one', () {
    final effective = ExpiryEngine.evaluate(
      item([ShelfLifeRule(producedOn: CalendarDate(2026, 6, 1), duration: const ShelfDuration.months(12))]),
    );
    expect(effective.date, CalendarDate(2027, 5, 31));
    final week = ExpiryEngine.evaluate(
      item([ShelfLifeRule(producedOn: CalendarDate(2026, 12, 18), duration: const ShelfDuration.days(7))]),
    );
    expect(week.date, CalendarDate(2026, 12, 24));
  });

  test('month-only dates run to the end of the month', () {
    final effective = ExpiryEngine.evaluate(
      item([
        PrintedDateRule(
          kind: DateKind.expires,
          date: CalendarDate(2028, 2, 1),
          precision: DatePrecision.month,
        ),
      ]),
    );
    expect(effective.date, CalendarDate(2028, 2, 29));
  });

  test('shop dates only count when nothing else does', () {
    final sellBy = PrintedDateRule(kind: DateKind.sellBy, date: CalendarDate(2026, 12, 22));
    final useBy = PrintedDateRule(kind: DateKind.useBy, date: CalendarDate(2026, 12, 24));
    final both = ExpiryEngine.evaluate(item([sellBy, useBy]));
    expect(both.date, CalendarDate(2026, 12, 24));
    expect(both.advisoryOnly, isFalse);
    final alone = ExpiryEngine.evaluate(item([sellBy]));
    expect(alone.date, CalendarDate(2026, 12, 22));
    expect(alone.advisoryOnly, isTrue);
  });

  test('a tie is credited to the stricter rule', () {
    final effective = ExpiryEngine.evaluate(
      item([
        PrintedDateRule(kind: DateKind.bestBefore, date: CalendarDate(2026, 12, 28)),
        PrintedDateRule(kind: DateKind.useBy, date: CalendarDate(2026, 12, 28)),
      ]),
    );
    expect((effective.deciding!.rule as PrintedDateRule).kind, DateKind.useBy);
  });

  test('an override replaces every rule', () {
    final effective = ExpiryEngine.evaluate(
      item(
        [PrintedDateRule(kind: DateKind.useBy, date: CalendarDate(2026, 12, 22))],
        override: CalendarDate(2027, 3, 1),
      ),
    );
    expect(effective.date, CalendarDate(2027, 3, 1));
    expect(effective.isOverride, isTrue);
  });

  test('incomplete shelf life asks for the missing half', () {
    final noDate = ExpiryEngine.evaluate(item([const ShelfLifeRule(duration: ShelfDuration.months(12))]));
    expect(noDate.date, isNull);
    expect(noDate.incomplete.single.state, OutcomeState.needsProductionDate);
    final noLife = ExpiryEngine.evaluate(item([ShelfLifeRule(producedOn: today)]));
    expect(noLife.incomplete.single.state, OutcomeState.needsShelfLife);
  });

  test('urgency follows the warning window', () {
    EffectiveDate dated(CalendarDate date) =>
        ExpiryEngine.evaluate(item([PrintedDateRule(kind: DateKind.useBy, date: date)]));
    expect(UrgencyRules.classify(dated(today.addDays(-1)), today, 2), Urgency.expired);
    expect(UrgencyRules.classify(dated(today), today, 2), Urgency.today);
    expect(UrgencyRules.classify(dated(today.addDays(2)), today, 2), Urgency.soon);
    expect(UrgencyRules.classify(dated(today.addDays(3)), today, 2), Urgency.later);
    expect(
      UrgencyRules.classify(ExpiryEngine.evaluate(item([const AfterOpeningRule(duration: ShelfDuration.days(3))])), today, 2),
      Urgency.waiting,
    );
    expect(UrgencyRules.classify(ExpiryEngine.evaluate(item([])), today, 2), Urgency.undated);
  });

  test('items and rules survive a JSON round trip', () {
    final original = item(
      [
        PrintedDateRule(kind: DateKind.useBy, date: CalendarDate(2026, 12, 22), source: RuleSource.label, snippet: 'USE BY 22/12'),
        const AfterOpeningRule(duration: ShelfDuration.days(3)),
        const AfterPurchaseRule(duration: ShelfDuration.weeks(1)),
        ShelfLifeRule(producedOn: CalendarDate(2026, 6, 1), duration: const ShelfDuration.months(12)),
      ],
      opened: today,
    ).copyWith(leadDays: 4, notes: 'Top shelf', spot: StorageSpot.fridge);
    final copy = ShelfItem.fromJson(original.toJson())!;
    expect(copy.rules, original.rules);
    expect(copy.openedOn, today);
    expect(copy.leadDays, 4);
    expect(copy.spot, StorageSpot.fridge);
    expect(copy.notes, 'Top shelf');
    expect(copy.createdAt, original.createdAt);
    expect((copy.rules.first as PrintedDateRule).snippet, 'USE BY 22/12');
    expect(ShelfItem.fromJson({'id': 'x'}), isNull);
  });
}
