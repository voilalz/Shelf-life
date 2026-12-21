import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_life/src/domain/calendar_date.dart';
import 'package:shelf_life/src/domain/digest.dart';
import 'package:shelf_life/src/domain/item.dart';
import 'package:shelf_life/src/domain/label_rule.dart';
import 'package:shelf_life/src/domain/settings.dart';
import 'package:shelf_life/src/l10n/strings.dart';

final now = DateTime(2026, 12, 20, 9, 30);
final today = CalendarDate(2026, 12, 20);
const settings = AppSettings(leadDays: 2, digestHour: 8, digestMinute: 0);
const en = EnglishStrings();

ShelfItem useBy(String name, CalendarDate date, {ItemStatus status = ItemStatus.active}) =>
    ShelfItem.create(name: name, now: now).copyWith(
      rules: [PrintedDateRule(kind: DateKind.useBy, date: date)],
      status: status,
    );

void main() {
  final items = [
    useBy('Milk', today),
    useBy('Yogurt', today.addDays(1)),
    useBy('Ham', today.addDays(5)),
    useBy('Bread', today.addDays(-1)),
    useBy('Cheese', today.addDays(-10)),
    useBy('Old soup', today, status: ItemStatus.used),
  ];

  test('a day groups what is due, what is close and what just lapsed', () {
    final digest = DigestPlanner.build(items, today, settings);
    expect(digest.dueToday.map((e) => e.item.name), ['Milk']);
    expect(digest.dueSoon.map((e) => e.item.name), ['Yogurt']);
    expect(digest.lapsed.map((e) => e.item.name), ['Bread']);
    expect(digest.olderExpiredCount, 1);
    expect(en.digestTitle(digest), 'Milk expires today');
    expect(en.digestSummary(digest), 'Expired: Bread · Today: Milk · Tomorrow: Yogurt · 1 already expired');
    expect(en.digestLines(digest), [
      'Expired yesterday · Bread',
      'Today · Milk',
      'Tomorrow · Yogurt',
      '1 more already expired - check your shelf',
    ]);
  });

  test('the same digest in French, Chinese and Japanese', () {
    final digest = DigestPlanner.build(items, today, settings);
    const fr = FrenchStrings();
    expect(fr.digestTitle(digest), 'Milk expire aujourd’hui');
    expect(
      fr.digestSummary(digest),
      'Expiré\u00A0: Bread · Aujourd’hui\u00A0: Milk · Demain\u00A0: Yogurt · 1 déjà expiré',
    );
    expect(fr.digestLines(digest), [
      'Expiré hier · Bread',
      'Aujourd’hui · Milk',
      'Demain · Yogurt',
      '1 autre déjà expiré – vérifiez votre stock',
    ]);

    const zh = ChineseStrings();
    expect(zh.digestTitle(digest), 'Milk今天到期');
    expect(zh.digestSummary(digest), '已过期：Bread · 今天：Milk · 明天：Yogurt · 另有1件早已过期');
    expect(zh.digestLines(digest), [
      '昨天已过期 · Bread',
      '今天 · Milk',
      '明天 · Yogurt',
      '另有1件早已过期，请检查库存',
    ]);

    const ja = JapaneseStrings();
    expect(ja.digestTitle(digest), 'Milkの期限は今日です');
    expect(ja.digestSummary(digest), '期限切れ：Bread · 今日：Milk · 明日：Yogurt · ほかに期限切れ1件');
    expect(ja.digestLines(digest), [
      '昨日で期限切れ · Bread',
      '今日 · Milk',
      '明日 · Yogurt',
      'ほかに1件が期限切れです。在庫を確認してください',
    ]);
  });

  test('titles count several items', () {
    final digest = DigestPlanner.build(
      [useBy('A', today), useBy('B', today)],
      today,
      settings,
    );
    expect(en.digestTitle(digest), '2 items expire today');
    final soon = DigestPlanner.build([useBy('Ham', today.addDays(2))], today, settings);
    expect(en.digestTitle(soon), 'Ham expires in 2 days');

    expect(const FrenchStrings().digestTitle(digest), '2 produits expirent aujourd’hui');
    expect(const FrenchStrings().digestTitle(soon), 'Ham expire dans 2 jours');
    expect(const ChineseStrings().digestTitle(digest), '2件物品今天到期');
    expect(const ChineseStrings().digestTitle(soon), 'Ham将于2天后到期');
    expect(const JapaneseStrings().digestTitle(digest), '今日が期限のものが2件あります');
    expect(const JapaneseStrings().digestTitle(soon), 'Hamの期限は2日後です');
  });

  test('items lapsed long ago never cause a digest on their own', () {
    final digest = DigestPlanner.build([useBy('Cheese', today.addDays(-10))], today, settings);
    expect(digest.isEmpty, isTrue);
  });

  test('a per-item warning window overrides the default', () {
    final early = useBy('Wine', today.addDays(6)).copyWith(leadDays: 7);
    expect(DigestPlanner.build([early], today, settings).dueSoon, hasLength(1));
  });

  test('the plan has one digest per day, only on days that need one', () {
    final plan = DigestPlanner.plan(items, settings, now);
    expect(
      plan.map((d) => d.digest.day),
      [for (var offset = 1; offset <= 6; offset++) today.addDays(offset)],
    );
    expect(plan.first.id, 20261221);
    expect(plan.first.fireAt, DateTime(2026, 12, 21, 8));
    expect(en.digestTitle(plan.first.digest), 'Yogurt expires today');
  });

  test("today's digest is planned while its time is still ahead", () {
    final plan = DigestPlanner.plan(items, settings, DateTime(2026, 12, 20, 7));
    expect(plan.first.digest.day, today);
  });

  test('nothing is planned when the digest is off or the shelf is empty', () {
    expect(DigestPlanner.plan(items, settings.copyWith(digestEnabled: false), now), isEmpty);
    expect(DigestPlanner.plan(const [], settings, now), isEmpty);
  });
}
