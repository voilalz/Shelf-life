import '../data/shelf_store.dart' show BackupProblem;
import '../domain/calendar_date.dart';
import '../domain/digest.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';

/// Every word Shelf-life shows, in one language.
///
/// Each language implements the messages. The methods at the end of this
/// class decide which message fits a situation, so that logic is written
/// once for every language. This is plain Dart with no BuildContext, so the
/// digest notifications are worded the same way as the screens.
///
/// A language that misses a message does not compile, so no screen can
/// fall back to English by accident.
abstract class ShelfStrings {
  const ShelfStrings();

  AppLanguage get language;

  // ------------------------------------------------------------------ dates

  /// "Dec 28", with the year added when it is not [today]'s year.
  String shortDate(CalendarDate date, {CalendarDate? today});

  /// "Mon, Dec 28", with the year when it is not [today]'s year.
  String dateWithWeekday(CalendarDate date, {CalendarDate? today});

  /// "Mar 2027", for month-only dates.
  String monthYear(CalendarDate date);

  /// A date nobody can misread whatever order they write dates in:
  /// "3 Apr 2027".
  String unambiguousDate(CalendarDate date);

  /// A day in the coming week as a digest names it: "Fri".
  String digestWeekday(CalendarDate date);

  /// Relative days in running text: "today", "tomorrow", "yesterday".
  String get relativeToday;
  String get relativeTomorrow;
  String get relativeYesterday;

  /// Lengths of time for [inSpan] and [spanAgo]: "3 days".
  String spanDays(int days);
  String spanMonths(int months);
  String spanYears(int years);

  /// "in 3 days".
  String inSpan(String span);

  /// "3 days ago".
  String spanAgo(String span);

  /// Day names that start a line: "Today", "Tomorrow", "Yesterday".
  String get dayToday;
  String get dayTomorrow;
  String get dayYesterday;

  // -------------------------------------------------------------- durations

  /// "3 days", "1 week", "12 months", or "same day" for zero days.
  String duration(ShelfDuration duration);

  /// A unit on its own, for the unit chips: "days".
  String durationUnit(DurationUnit unit);

  // ------------------------------------------------------- the label rules

  String spotName(StorageSpot spot);

  String dateOrderName(DateOrder order);

  /// "31/12/2026 is 31 December 2026".
  String dateOrderExample(String example);

  /// The kind of a printed date on its own, for chips: "Use by".
  String dateKindName(DateKind kind);

  /// A printed date: "Use by Dec 24".
  String printedOnDay(DateKind kind, String date);

  /// A month-only printed date: "Expires Mar 2028".
  String printedInMonth(DateKind kind, String month);

  /// Where an effective date comes from: "Use by date".
  String printedDaySource(DateKind kind);

  /// "Expires Mar 2028 (end of month)".
  String printedMonthSource(DateKind kind, String month);

  /// "3 days once opened".
  String onceOpened(ShelfDuration duration);

  /// "Keeps 3 days after opening".
  String keepsAfterOpening(ShelfDuration duration);

  /// "Opened Dec 20 + 3 days".
  String openedPlus(String date, ShelfDuration duration);

  /// "3 days from purchase".
  String fromPurchase(ShelfDuration duration);

  /// "Bought Dec 18 + 5 days", or "Bought + 5 days" with no [date].
  String boughtPlus(String? date, ShelfDuration duration);

  /// "Shelf life".
  String get shelfLifeName;

  /// "Shelf life 12 months - add the production date".
  String shelfLifeNeedsProductionDate(ShelfDuration duration);

  /// "Made Jun 1 - add the shelf life".
  String madeNeedsShelfLife(String date);

  /// "Made Jun 1 + 12 months".
  String madePlus(String date, ShelfDuration duration);

  /// "Made Jun 1, keeps 12 months".
  String madeKeeps(String date, ShelfDuration duration);

  /// "Keeps 12 months from production".
  String keepsFromProduction(ShelfDuration duration);

  /// "Made Jun 1".
  String madeOn(String date);

  /// An assumption the label parser made, as shown under the label.
  String parseNote(ParseNote note);

  String backupProblem(BackupProblem problem);

  // ---------------------------------------------------------------- general

  String get cancel;
  String get undo;
  String get allow;
  String get more;
  String get remove;
  String get delete;
  String get discard;
  String get clear;
  String get options;
  String get fewerDays;
  String get moreDays;
  String get tapToChange;

  // ---------------------------------------------- badges and the date card

  /// Under the icon of an item that is still sealed.
  String get badgeSealed;

  /// Under the icon of an item with no date.
  String get badgeNoDate;

  /// Under the number of days: "days", "day", "today", or "late" when
  /// [days] is negative.
  String badgeUnit(int days);

  /// What a screen reader says for a sealed item.
  String get badgeSealedSemantics;

  /// "3 days left", "Last day today", "Expired 2 days ago".
  String badgeSemantics(int days);

  String get noDateYet;

  /// "Good until Thu, Dec 24".
  String goodUntil(String date);

  /// "Expired Thu, Dec 24".
  String expiredOn(String date);

  /// The line under the headline date, given [relative] such as "in 3
  /// days": the user's own date, only a shop date, already lapsed, or the
  /// last good day.
  String ownDateDetail(String relative);
  String shopDateOnlyDetail(String relative);
  String lapsedDetail(String relative);
  String lastGoodDayDetail(String relative);

  String get countsDownOnceOpened;
  String get almostThere;
  String get addProductionDateToGetDate;
  String get addShelfLifeToGetDate;
  String get scanOrTypeLabel;

  // ------------------------------------------------------------- home page

  String get dailyDigest;
  String get history;
  String get settings;
  String get addItem;
  String get scanALabel;
  String get scanALabelSubtitle;
  String get readASavedPhoto;
  String get typeItIn;

  String get sectionExpired;
  String get sectionToday;
  String get sectionTomorrow;
  String get sectionWithinAWeek;
  String get sectionLater;
  String get sectionNeedsADate;

  String get notificationsOffNotice;

  /// Shown when the saved shelf was damaged and set aside as [fileName].
  String recoveryNotice(String fileName);

  String get sealed;
  String get yourOwnDate;
  String get tapToAddADate;
  String get usedUp;
  String get thrownOut;
  String itemUsedUp(String name);
  String itemThrownOut(String name);
  String get openedToday;
  String itemMarkedOpened(String name);
  String itemOpenedGoodUntil(String name, String date);

  String get digestOff;
  String get digestOffHint;
  String get nothingToReport;

  /// "Nothing reaches its date in the next 45 days."
  String nothingInHorizon(int days);

  String nextDigestToday(String clock);
  String nextDigestTomorrow(String clock);

  /// The next digest on a later [day], such as "Next digest on Fri at
  /// 08:00".
  String nextDigestOn(CalendarDate day, CalendarDate today, String clock);

  String get emptyShelfTitle;
  String get emptyShelfBody;
  String get typeItInInstead;

  // ----------------------------------------------------------- item editor

  String get noTextFound;
  String get noDatesFound;
  String couldNotReadPhoto(String detail);
  String get boughtOnHelp;
  String get openedOnHelp;
  String get goodUntilHelp;
  String get giveItAName;
  String couldNotSave(String error);
  String deleteItemTitle(String name);
  String get deleteItemMessage;
  String get discardChangesTitle;
  String get discardChangesMessage;
  String get editItem;
  String get markUsedUp;
  String get markThrownOut;
  String get nameLabel;
  String get nameHint;
  String get labelHeading;
  String get labelFieldLabel;

  /// Examples of label text, one per line.
  String get labelFieldHint;
  String get scanLabel;
  String get fromPhoto;
  String get addDateOrShelfLife;
  String get datesHeading;
  String get bought;
  String get opened;
  String get stillSealed;

  /// "Thu, Dec 24. Tap the date to change it."
  String openedTapToChange(String date);
  String get changeOpeningDate;
  String get reminderHeading;
  String get useMyOwnDate;
  String myOwnDate(String date);
  String get ownDateSubtitle;
  String get backToLabelDates;
  String get notesLabel;
  String addedOn(String date);
  String get saveItem;
  String get saveChanges;
  String get tapToAddProductionDate;
  String get tapToAddShelfLife;
  String fromTheLabel(String snippet);
  String get addedByYou;

  /// When the item first shows in the digest: "In the digest from 2 days
  /// before".
  String leadDaysTitle(int days);
  String get appDefault;
  String get justForThisItem;

  // ------------------------------------------------------------ rule sheet

  String get ruleTypePrinted;
  String get ruleTypeOpening;
  String get ruleTypeShelfLife;
  String get ruleTypePurchase;
  String get addARule;
  String get editRule;
  String get anyDayInMonth;
  String get dateOnLabel;
  String get productionDateHelp;
  String get keepsOnceOpenedPrompt;
  String get keepsFromPurchasePrompt;
  String get shelfLifePrompt;
  String get chooseProductionDate;
  String get productionDateHint;
  String get addRule;
  String get updateRule;
  String get shopDatesNote;
  String get monthOnly;
  String get monthOnlySubtitle;
  String get amount;

  // -------------------------------------------------------------- settings

  String get languageHeading;
  String get languageSystemDefault;

  /// The settings row when the app follows the phone, which is currently
  /// in [nativeName]: "System default (English)".
  String languageSystemChoice(String nativeName);

  /// Says that the choice does not limit which labels can be read.
  String get languageNote;

  /// [language]'s name in this language: "French".
  String languageName(AppLanguage language);

  String get sendDailyDigest;
  String get sendDailyDigestSubtitle;
  String get time;
  String get warnMe;

  /// "2 days before, and on the day".
  String warnMeSubtitle(int days);
  String get notificationsBlocked;
  String get notificationsBlockedSubtitle;
  String get sendTestDigest;
  String get sendTestDigestSubtitle;
  String get testDigestSent;
  String get readingLabelsHeading;
  String get dateOrderExplainer;
  String get yourDataHeading;
  String get exportBackup;
  String get exportBackupSubtitle;
  String get importBackup;
  String get importBackupSubtitle;

  /// "3 used up or thrown out".
  String historyCount(int count);
  String get aboutHeading;
  String get staysOnPhone;
  String get staysOnPhoneBody;
  String get aboutBody;

  // ---------------------------------------------------------------- backup

  String get saveBackupDialogTitle;
  String get backupSaved;
  String couldNotSaveBackup(String error);
  String get chooseBackupDialogTitle;
  String couldNotOpenFile(String error);
  String get importBackupTitle;
  String get importBackupExplainer;
  String get replace;
  String get merge;
  String restoredItems(int count);
  String mergedItems(int added, int updated);

  // ----------------------------------------------------------- digest page

  /// "One message at 08:00 on days when ...", for a warning window of
  /// [leadDays].
  String digestExplainer(String time, int leadDays);
  String get digestTurnedOff;
  String get turnItOnInSettings;
  String get nothingScheduled;
  String get couldNotSchedule;
  String get todaysDigestSent;
  String get sendNow;

  // --------------------------------------------------------------- history

  String get clearHistory;
  String get clearHistoryTitle;
  String clearHistoryMessage(int count);
  String get historyEmpty;
  String historySummary(int used, int thrownOut);

  /// "Used up Dec 20 · Fridge".
  String historyLine({
    required bool used,
    required String date,
    required String spot,
  });
  String backOnShelf(String name);
  String get putBackOnShelf;
  String get deleteForGood;

  // ---------------------------------------------------- digest notification

  String expiresToday(String name);
  String countExpireToday(int count);

  /// One item expiring [relative], such as "tomorrow" or "in 2 days".
  String expiresRelative(String name, String relative);
  String countExpireSoon(int count);
  String expiredYesterday(String name);
  String countExpiredYesterday(int count);

  /// Starts the group of items that lapsed, in the one-line summary.
  String get summaryExpired;

  /// "Today: Milk, Eggs".
  String summaryGroup(String label, List<String> names);

  /// "2 already expired".
  String alreadyExpired(int count);

  /// Starts the line of an item that lapsed yesterday.
  String get lineExpiredYesterday;

  /// "2 more already expired - check your shelf".
  String moreAlreadyExpired(int count);

  /// The test message sent when nothing is due within [leadDays].
  String testDigestNothingTitle(int leadDays);
  String get testDigestNothingBody;

  /// The notification channel's description in the phone's settings.
  String get digestChannelDescription;

  // =========================================== decided once for every language

  /// The notification channel's name in the phone's settings.
  String get digestChannelName => dailyDigest;

  /// "today", "tomorrow", "in 3 days", "yesterday", "5 days ago",
  /// "in 4 months".
  String relative(CalendarDate date, CalendarDate today) {
    final days = today.daysUntil(date);
    if (days == 0) return relativeToday;
    if (days == 1) return relativeTomorrow;
    if (days == -1) return relativeYesterday;
    final magnitude = days.abs();
    final String span;
    if (magnitude < 60) {
      span = spanDays(magnitude);
    } else if (magnitude < 730) {
      span = spanMonths((magnitude / 30.4).round());
    } else {
      span = spanYears((magnitude / 365.25).round());
    }
    return days > 0 ? inSpan(span) : spanAgo(span);
  }

  /// How a day is named in a digest line: "Today", "Tomorrow", "Fri" for
  /// the coming week, then "Dec 28".
  String digestDay(CalendarDate date, CalendarDate today) {
    final days = today.daysUntil(date);
    if (days == 0) return dayToday;
    if (days == 1) return dayTomorrow;
    if (days == -1) return dayYesterday;
    if (days > 1 && days < 7) return digestWeekday(date);
    return shortDate(date, today: today);
  }

  /// The day a scheduled digest is shown on its card: "Today", "Tomorrow",
  /// then "Mon, Dec 28".
  String digestCardDay(CalendarDate date, CalendarDate today) {
    final days = today.daysUntil(date);
    if (days == 0) return dayToday;
    if (days == 1) return dayTomorrow;
    return dateWithWeekday(date, today: today);
  }

  /// "Next digest tomorrow at 08:00".
  String nextDigestTitle(CalendarDate day, CalendarDate today, String clock) {
    final days = today.daysUntil(day);
    if (days == 0) return nextDigestToday(clock);
    if (days == 1) return nextDigestTomorrow(clock);
    return nextDigestOn(day, today, clock);
  }

  /// A short title for a rule, such as "Use by Dec 28" or "3 days once
  /// opened".
  String ruleTitle(LabelRule rule, CalendarDate today) {
    switch (rule) {
      case final PrintedDateRule printed:
        return printed.precision == DatePrecision.month
            ? printedInMonth(printed.kind, monthYear(printed.date))
            : printedOnDay(printed.kind, shortDate(printed.date, today: today));
      case final AfterOpeningRule opening:
        return onceOpened(opening.duration);
      case final AfterPurchaseRule purchase:
        return fromPurchase(purchase.duration);
      case final ShelfLifeRule life:
        final produced = life.producedOn;
        final duration = life.duration;
        if (produced != null && duration != null) {
          return madeKeeps(shortDate(produced, today: today), duration);
        }
        if (duration != null) return keepsFromProduction(duration);
        if (produced != null) return madeOn(shortDate(produced, today: today));
        return shelfLifeName;
    }
  }

  /// A short line saying where a rule's date comes from, such as "Opened
  /// Dec 20 + 3 days" or "Best before date".
  String ruleSource(
    LabelRule rule, {
    CalendarDate? today,
    CalendarDate? openedOn,
    CalendarDate? purchasedOn,
  }) {
    switch (rule) {
      case final PrintedDateRule printed:
        return printed.precision == DatePrecision.month
            ? printedMonthSource(printed.kind, monthYear(printed.date))
            : printedDaySource(printed.kind);
      case final AfterOpeningRule opening:
        if (openedOn == null) return onceOpened(opening.duration);
        return openedPlus(shortDate(openedOn, today: today), opening.duration);
      case final AfterPurchaseRule purchase:
        return boughtPlus(
          purchasedOn == null ? null : shortDate(purchasedOn, today: today),
          purchase.duration,
        );
      case final ShelfLifeRule life:
        final produced = life.producedOn;
        final duration = life.duration;
        if (produced == null && duration == null) return shelfLifeName;
        if (produced == null) return shelfLifeNeedsProductionDate(duration!);
        final made = shortDate(produced, today: today);
        if (duration == null) return madeNeedsShelfLife(made);
        return madePlus(made, duration);
    }
  }

  /// The notification's title.
  String digestTitle(DailyDigest digest) {
    final dueToday = digest.dueToday;
    final dueSoon = digest.dueSoon;
    final lapsed = digest.lapsed;
    if (dueToday.isNotEmpty) {
      return dueToday.length == 1
          ? expiresToday(dueToday.first.item.name)
          : countExpireToday(dueToday.length);
    }
    if (dueSoon.isNotEmpty) {
      if (dueSoon.length == 1) {
        final entry = dueSoon.first;
        return expiresRelative(
          entry.item.name,
          relative(entry.effectiveDate, digest.day),
        );
      }
      return countExpireSoon(dueSoon.length);
    }
    if (lapsed.length == 1) return expiredYesterday(lapsed.first.item.name);
    return countExpiredYesterday(lapsed.length);
  }

  /// One line for the collapsed notification, grouped by day:
  /// "Today: Milk · Tomorrow: Ham, Eggs · Fri: Spinach".
  String digestSummary(DailyDigest digest) {
    final groups = <String, List<String>>{};
    for (final entry in digest.allEntries) {
      final label = entry.daysLeft < 0
          ? summaryExpired
          : digestDay(entry.effectiveDate, digest.day);
      groups.putIfAbsent(label, () => []).add(entry.item.name);
    }
    final parts = [
      for (final group in groups.entries) summaryGroup(group.key, group.value),
      if (digest.olderExpiredCount > 0) alreadyExpired(digest.olderExpiredCount),
    ];
    return parts.join(' · ');
  }

  /// One line per item for the expanded notification.
  List<String> digestLines(DailyDigest digest) => [
    for (final entry in digest.allEntries)
      '${entry.daysLeft < 0 ? lineExpiredYesterday : digestDay(entry.effectiveDate, digest.day)} · ${entry.item.name}',
    if (digest.olderExpiredCount > 0)
      moreAlreadyExpired(digest.olderExpiredCount),
  ];
}
