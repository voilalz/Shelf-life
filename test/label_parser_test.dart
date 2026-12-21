import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_life/src/domain/calendar_date.dart';
import 'package:shelf_life/src/domain/label_parser.dart';
import 'package:shelf_life/src/domain/label_rule.dart';
import 'package:shelf_life/src/domain/settings.dart';
import 'package:shelf_life/src/l10n/strings.dart';

final today = CalendarDate(2026, 12, 20);
const en = EnglishStrings();

/// The parser's notes as the English editor shows them.
List<String> notesOf(LabelParseResult result) => [
  for (final note in result.notes) en.parseNote(note),
];

LabelParseResult parse(String text, {DateOrder order = DateOrder.dayFirst}) =>
    LabelParser.parse(text, today: today, order: order);

PrintedDateRule printed(DateKind kind, int y, int m, int d, {bool month = false}) =>
    PrintedDateRule(
      kind: kind,
      date: CalendarDate(y, m, d),
      precision: month ? DatePrecision.month : DatePrecision.day,
    );

void main() {
  group('normalize', () {
    test('keeps length and folds full-width text', () {
      const input = 'ＥＸＰ　２０２７／０３';
      final normalized = LabelParser.normalize(input);
      expect(normalized.length, input.length);
      expect(normalized, 'exp 2027/03');
    });

    test('reads the letter O between digits as zero', () {
      expect(LabelParser.normalize('EXP 2O27-O3'), 'exp 2027-03');
      expect(LabelParser.normalize('10oz'), '10oz');
    });
  });

  group('English labels', () {
    test('best before plus a time once opened', () {
      final result = parse('Best before 12 MAR 2027. Once opened use within 5 days.');
      expect(result.rules, [
        printed(DateKind.bestBefore, 2027, 3, 12),
        const AfterOpeningRule(duration: ShelfDuration.days(5)),
      ]);
      expect(result.notes, isEmpty);
    });

    test('use by with day-first numeric date', () {
      final result = parse('USE BY: 24/12/2026');
      expect(result.rules, [printed(DateKind.useBy, 2026, 12, 24)]);
    });

    test('month name forms', () {
      expect(parse('Best by Jan 15, 2027').rules, [printed(DateKind.bestBefore, 2027, 1, 15)]);
      expect(parse('BB 28DEC26').rules, [printed(DateKind.bestBefore, 2026, 12, 28)]);
      expect(parse('Use by 1st February 2027').rules, [printed(DateKind.useBy, 2027, 2, 1)]);
    });

    test('a false start does not hide the real date', () {
      final result = parse('Once opened use within 3 days 28 DEC 2026');
      expect(result.rules, [
        printed(DateKind.bestBefore, 2026, 12, 28),
        const AfterOpeningRule(duration: ShelfDuration.days(3)),
      ]);
    });

    test('best before end with a two-digit year reads as month and year', () {
      final result = parse('BEST BEFORE END: MAR 27');
      expect(result.rules, [printed(DateKind.bestBefore, 2027, 3, 1, month: true)]);
      expect((result.rules.single as PrintedDateRule).lastDay, CalendarDate(2027, 3, 31));
    });

    test('EXP month/year and a period-after-opening symbol', () {
      final result = parse('LOT A1234 EXP 03/2028\n12M');
      expect(result.rules, [
        printed(DateKind.expires, 2028, 3, 1, month: true),
        const AfterOpeningRule(duration: ShelfDuration.months(12)),
      ]);
      expect(result.notes.single.kind, ParseNoteKind.assumedAfterOpening);
      expect(notesOf(result).single, contains('counts from opening'));
    });

    test('EXP 12/27 is December 2027, not 27 December', () {
      expect(parse('EXP 12/27').rules, [printed(DateKind.expires, 2027, 12, 1, month: true)]);
      expect(
        parse('EXP 12/27', order: DateOrder.monthFirst).rules,
        [printed(DateKind.expires, 2027, 12, 1, month: true)],
      );
    });

    test('US sell-by and use-by without a year', () {
      final result = parse('SELL BY 12/22 USE BY 12/24', order: DateOrder.monthFirst);
      expect(result.rules, [
        printed(DateKind.sellBy, 2026, 12, 22),
        printed(DateKind.useBy, 2026, 12, 24),
      ]);
      expect(notesOf(result), everyElement(contains('2026 was assumed')));
    });

    test('a missing year picks the nearest one', () {
      expect(parse('Use by 5 Jan').rules, [printed(DateKind.useBy, 2027, 1, 5)]);
      expect(parse('Use by 15 Dec').rules, [printed(DateKind.useBy, 2026, 12, 15)]);
    });

    test('ambiguous all-number dates follow the date order setting', () {
      final dayFirst = parse('Best before 03/04/2027');
      expect(dayFirst.rules, [printed(DateKind.bestBefore, 2027, 4, 3)]);
      expect(dayFirst.notes.single.date, CalendarDate(2027, 4, 3));
      expect(notesOf(dayFirst).single, contains('3 Apr 2027'));
      final monthFirst = parse('Best before 03/04/2027', order: DateOrder.monthFirst);
      expect(monthFirst.rules, [printed(DateKind.bestBefore, 2027, 3, 4)]);
    });

    test('durations count from purchase or opening by their wording', () {
      expect(parse('Use within 3 days of purchase').rules, [
        const AfterPurchaseRule(duration: ShelfDuration.days(3)),
      ]);
      expect(parse('Keeps 5 days in the fridge').rules, [
        const AfterPurchaseRule(duration: ShelfDuration.days(5)),
      ]);
      expect(parse('Use within 3-5 days of opening').rules, [
        const AfterOpeningRule(duration: ShelfDuration.days(3)),
      ]);
      expect(parse('Once opened consume within 24 hours').rules, [
        const AfterOpeningRule(duration: ShelfDuration.days(1)),
      ]);
      expect(parse('Once opened use within two weeks').rules, [
        const AfterOpeningRule(duration: ShelfDuration.weeks(2)),
      ]);
    });

    test('shelf life measured from manufacture', () {
      final result = parse('Best before 18 months from date of manufacture\nMFG 01/06/2026');
      expect(result.rules, [
        ShelfLifeRule(producedOn: CalendarDate(2026, 6, 1), duration: const ShelfDuration.months(18)),
      ]);
    });

    test('display until is kept as a shop date', () {
      expect(parse('Display until 22 Dec').rules, [printed(DateKind.displayUntil, 2026, 12, 22)]);
    });

    test('a heading read apart from its date is matched up', () {
      final result = parse('28 DEC 2026\nBEST BEFORE: SEE TOP OF PACK');
      expect(result.rules, [printed(DateKind.bestBefore, 2026, 12, 28)]);
    });

    test('prices, times and weights are not dates', () {
      final result = parse('Price 3.20 Best before 28/12/2026 14:32 1.5 kg', order: DateOrder.monthFirst);
      expect(result.rules, [printed(DateKind.bestBefore, 2026, 12, 28)]);
      expect(parse('Packed 14h30').rules, isEmpty);
    });

    test('opened and bought dates are picked up', () {
      final result = parse('Opened 18/12/2026\nUse within 3 days of opening');
      expect(result.openedOn, CalendarDate(2026, 12, 18));
      expect(result.rules, [const AfterOpeningRule(duration: ShelfDuration.days(3))]);
    });

    test('two stray dates: the later one is the expiry', () {
      final result = parse('01.06.2026 01.06.2028');
      expect(result.rules, [printed(DateKind.bestBefore, 2028, 6, 1)]);
      expect(result.notes, hasLength(2));
    });

    test('a production date alone asks for the shelf life', () {
      final result = parse('Packed on 15/12/2026');
      expect(result.rules, [ShelfLifeRule(producedOn: CalendarDate(2026, 12, 15))]);
      expect(notesOf(result).single, contains('no shelf life'));
    });

    test('empty text gives nothing', () {
      expect(parse('   ').isEmpty, isTrue);
      expect(parse('Keep refrigerated').rules, isEmpty);
    });
  });

  group('Chinese, Japanese and Korean labels', () {
    test('production date plus shelf life', () {
      final result = parse('生产日期：2026年06月01日\n保质期：12个月');
      expect(result.rules, [
        ShelfLifeRule(producedOn: CalendarDate(2026, 6, 1), duration: const ShelfDuration.months(12)),
      ]);
    });

    test('production date printed away from its heading', () {
      final result = parse('保质期：18个月\n生产日期：见包装\n20261105A2');
      expect(result.rules, [
        ShelfLifeRule(producedOn: CalendarDate(2026, 11, 5), duration: const ShelfDuration.months(18)),
      ]);
    });

    test('a stray stamped date becomes the production date', () {
      final result = parse('保质期12个月\n2026.05.20');
      expect(result.rules, [
        ShelfLifeRule(producedOn: CalendarDate(2026, 5, 20), duration: const ShelfDuration.months(12)),
      ]);
      expect(notesOf(result).single, contains('production date'));
    });

    test('full-width digits and an explicit end date', () {
      expect(parse('保质期至：２０２７年０３月０１日').rules, [printed(DateKind.bestBefore, 2027, 3, 1)]);
      expect(parse('有效期至 2027/08').rules, [printed(DateKind.expires, 2027, 8, 1, month: true)]);
    });

    test('Chinese numerals after opening', () {
      expect(parse('开封后请于三天内食用完毕').rules, [
        const AfterOpeningRule(duration: ShelfDuration.days(3)),
      ]);
      expect(parse('开封后6个月内使用').rules, [
        const AfterOpeningRule(duration: ShelfDuration.months(6)),
      ]);
    });

    test('Japanese yy.mm.dd with year-first order', () {
      expect(parse('賞味期限 27.03.15', order: DateOrder.yearFirst).rules, [
        printed(DateKind.bestBefore, 2027, 3, 15),
      ]);
    });

    test('Korean use-by', () {
      expect(parse('소비기한: 2027.01.15').rules, [printed(DateKind.useBy, 2027, 1, 15)]);
    });

    test('shelf life without any production date asks for it', () {
      final result = parse('保质期：12个月');
      expect(result.rules, [const ShelfLifeRule(duration: ShelfDuration.months(12))]);
      expect(result.notes.single.duration, const ShelfDuration.months(12));
      expect(notesOf(result).single, contains('no production date'));
    });
  });

  group('European labels', () {
    test('German, French, Italian, Spanish and Dutch wording', () {
      expect(parse('Zu verbrauchen bis: 28.12.').rules, [printed(DateKind.useBy, 2026, 12, 28)]);
      expect(parse('MHD 31.01.2027').rules, [printed(DateKind.bestBefore, 2027, 1, 31)]);
      expect(
        parse('À consommer de préférence avant fin: 06/2027').rules,
        [printed(DateKind.bestBefore, 2027, 6, 1, month: true)],
      );
      expect(parse('Da consumarsi entro il 05/01/2027').rules, [printed(DateKind.useBy, 2027, 1, 5)]);
      expect(parse('Consumir preferentemente antes del 15/03/2027').rules, [
        printed(DateKind.bestBefore, 2027, 3, 15),
      ]);
      expect(parse('THT 10-02-2027').rules, [printed(DateKind.bestBefore, 2027, 2, 10)]);
    });
  });
}
