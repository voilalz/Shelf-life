import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_life/src/data/shelf_store.dart';
import 'package:shelf_life/src/domain/calendar_date.dart';
import 'package:shelf_life/src/domain/item.dart';
import 'package:shelf_life/src/domain/label_parser.dart';
import 'package:shelf_life/src/domain/label_rule.dart';
import 'package:shelf_life/src/domain/settings.dart';
import 'package:shelf_life/src/l10n/localizations.dart';

/// A Sunday.
final today = CalendarDate(2026, 12, 20);

const List<ShelfStrings> all = [
  EnglishStrings(),
  FrenchStrings(),
  ChineseStrings(),
  JapaneseStrings(),
];

List<String> inEvery(String Function(ShelfStrings s) word) => [
  for (final s in all) word(s),
];

void main() {
  group('the phone language', () {
    test('is the first one the app has, in the order the phone ranks them', () {
      expect(
        languageForLocales(const [Locale('de', 'DE'), Locale('ja', 'JP')]),
        AppLanguage.ja,
      );
      expect(languageForLocales(const [Locale('fr', 'CA')]), AppLanguage.fr);
      expect(languageForLocales(const [Locale('zh', 'CN')]), AppLanguage.zh);
      expect(
        languageForLocales(const [
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'SG'),
        ]),
        AppLanguage.zh,
      );
      expect(languageForLocales(const [Locale('de')]), AppLanguage.en);
      expect(languageForLocales(const []), AppLanguage.en);
    });

    test('passes over traditional Chinese, which the app does not have', () {
      expect(
        languageForLocales(const [Locale('zh', 'TW'), Locale('ja')]),
        AppLanguage.ja,
      );
      expect(
        languageForLocales(const [
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'HK'),
        ]),
        AppLanguage.en,
      );
    });

    test('maps to locales, with Chinese naming its script', () {
      expect(AppLanguage.zh.locale.scriptCode, 'Hans');
      expect(supportedLocales.map((l) => l.languageCode).toList(), ['en', 'fr', 'zh', 'ja']);
      expect(AppLanguage.fromCode('FR'), AppLanguage.fr);
      expect(AppLanguage.fromCode('de'), isNull);
      expect(stringsFor(AppLanguage.system).language, AppLanguage.en);
    });
  });

  group('every language', () {
    test('words every kind of date, place, note and problem', () {
      for (final s in all) {
        for (final kind in DateKind.values) {
          expect(s.dateKindName(kind), isNotEmpty);
          expect(s.printedOnDay(kind, 'X'), contains('X'));
          expect(s.printedInMonth(kind, 'Y'), contains('Y'));
          expect(s.printedDaySource(kind), isNotEmpty);
        }
        for (final spot in StorageSpot.values) {
          expect(s.spotName(spot), isNotEmpty);
        }
        for (final unit in DurationUnit.values) {
          expect(s.durationUnit(unit), isNotEmpty);
        }
        for (final order in DateOrder.values) {
          expect(s.dateOrderName(order), isNotEmpty);
        }
        for (final kind in ParseNoteKind.values) {
          final note = ParseNote(
            kind,
            quote: 'Q',
            heading: 'H',
            date: today,
            duration: const ShelfDuration.days(3),
          );
          expect(s.parseNote(note), isNotEmpty);
        }
        for (final problem in BackupProblem.values) {
          expect(s.backupProblem(problem), isNotEmpty);
        }
        for (final language in AppLanguage.values) {
          expect(s.languageName(language), isNotEmpty);
        }
      }
    });

    test('is a translation, not a copy of the English', () {
      const en = EnglishStrings();
      for (final s in all.skip(1)) {
        expect(s.settings, isNot(en.settings));
        expect(s.dailyDigest, isNot(en.dailyDigest));
        expect(s.emptyShelfTitle, isNot(en.emptyShelfTitle));
        expect(s.languageNote, isNot(en.languageNote));
      }
    });

    test('names its own language in the picker', () {
      expect(
        inEvery((s) => s.languageName(s.language)),
        [for (final s in all) s.language.nativeName],
      );
    });
  });

  group('dates', () {
    test('short dates add the year only when it differs', () {
      expect(inEvery((s) => s.shortDate(CalendarDate(2026, 12, 30), today: today)), [
        'Dec 30',
        '30 déc.',
        '12月30日',
        '12月30日',
      ]);
      expect(inEvery((s) => s.shortDate(CalendarDate(2027, 1, 1), today: today)), [
        'Jan 1, 2027',
        '1er janv. 2027',
        '2027年1月1日',
        '2027年1月1日',
      ]);
    });

    test('dates with the weekday', () {
      expect(inEvery((s) => s.dateWithWeekday(CalendarDate(2026, 12, 24), today: today)), [
        'Thu, Dec 24',
        'jeu. 24 déc.',
        '12月24日 周四',
        '12月24日(木)',
      ]);
    });

    test('relative days', () {
      expect(inEvery((s) => s.relative(today.addDays(3), today)), [
        'in 3 days',
        'dans 3 jours',
        '3天后',
        '3日後',
      ]);
      expect(inEvery((s) => s.relative(today.addDays(-5), today)), [
        '5 days ago',
        'il y a 5 jours',
        '5天前',
        '5日前',
      ]);
      expect(inEvery((s) => s.relative(today.addDays(1), today)), [
        'tomorrow',
        'demain',
        '明天',
        '明日',
      ]);
    });

    test('digests name the coming week by weekday', () {
      expect(inEvery((s) => s.digestDay(today.addDays(3), today)), [
        'Wed',
        'Mer.',
        '周三',
        '水曜',
      ]);
    });
  });

  group('rules', () {
    test('read naturally in each language', () {
      final useBy = PrintedDateRule(kind: DateKind.useBy, date: CalendarDate(2026, 12, 24));
      expect(inEvery((s) => s.ruleTitle(useBy, today)), [
        'Use by Dec 24',
        'À consommer jusqu’au 24 déc.',
        '12月24日前食用',
        '消費期限 12月24日',
      ]);

      final monthOnly = PrintedDateRule(
        kind: DateKind.expires,
        date: CalendarDate(2028, 3, 1),
        precision: DatePrecision.month,
      );
      expect(inEvery((s) => s.ruleTitle(monthOnly, today)), [
        'Expires Mar 2028',
        'Expire fin mars 2028',
        '有效期至2028年3月底',
        '使用期限 2028年3月末',
      ]);

      const opening = AfterOpeningRule(duration: ShelfDuration.days(3));
      expect(inEvery((s) => s.ruleTitle(opening, today)), [
        '3 days once opened',
        '3 jours après ouverture',
        '开封后3天',
        '開封後3日',
      ]);

      final life = ShelfLifeRule(
        producedOn: CalendarDate(2026, 6, 1),
        duration: const ShelfDuration.months(12),
      );
      expect(inEvery((s) => s.ruleTitle(life, today)), [
        'Made Jun 1, keeps 12 months',
        'Fabriqué le 1er juin, se conserve 12 mois',
        '6月1日生产，保质期12个月',
        '6月1日製造、保存期間12か月',
      ]);
    });

    test('say where the date comes from', () {
      const opening = AfterOpeningRule(duration: ShelfDuration.days(3));
      expect(
        inEvery((s) => s.ruleSource(opening, today: today, openedOn: CalendarDate(2026, 12, 18))),
        [
          'Opened Dec 18 + 3 days',
          'Ouvert le 18 déc. + 3 jours',
          '12月18日开封 + 3天',
          '12月18日開封 + 3日',
        ],
      );
    });
  });

  group('French', () {
    const fr = FrenchStrings();

    test('counts zero and one as singular', () {
      expect(fr.duration(const ShelfDuration.days(1)), '1 jour');
      expect(fr.duration(const ShelfDuration.days(2)), '2 jours');
      expect(fr.duration(const ShelfDuration.months(1)), '1 mois');
      expect(fr.duration(const ShelfDuration.years(2)), '2 ans');
      expect(fr.duration(const ShelfDuration.days(0)), 'le jour même');
      expect(fr.alreadyExpired(1), '1 déjà expiré');
      expect(fr.alreadyExpired(3), '3 déjà expirés');
      expect(fr.historySummary(0, 1), '0 utilisé, 1 jeté');
    });

    test('puts no-break spaces before colons and question marks', () {
      expect(fr.deleteItemTitle('Lait'), 'Supprimer Lait\u202F?');
      expect(fr.summaryGroup('Demain', ['Lait', 'Œufs']), 'Demain\u00A0: Lait, Œufs');
    });
  });

  test('parser notes quote the label with each language’s marks', () {
    const note = ParseNote(ParseNoteKind.productionDateTaken, quote: '2026.05.20');
    expect(inEvery((s) => s.parseNote(note)), [
      'Took "2026.05.20" as the production date.',
      '«\u202F2026.05.20\u202F» retenu comme date de fabrication.',
      '已将“2026.05.20”作为生产日期。',
      '「2026.05.20」を製造日としました。',
    ]);
  });

  test('English and plural counts', () {
    const en = EnglishStrings();
    expect(en.restoredItems(1), 'Restored 1 item from the backup');
    expect(en.restoredItems(3), 'Restored 3 items from the backup');
    expect(en.testDigestNothingTitle(0), 'Nothing expires today');
    expect(en.testDigestNothingTitle(2), 'Nothing expires in the next 2 days');
  });
}
