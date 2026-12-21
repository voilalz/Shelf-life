import '../data/shelf_store.dart' show BackupProblem;
import '../domain/calendar_date.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';
import 'shelf_strings.dart';

String _plural(int count, String one, String other) =>
    count == 1 ? one : other;

String _days(int count) => '$count ${_plural(count, 'day', 'days')}';

String _items(int count) => '$count ${_plural(count, 'item', 'items')}';

/// English, the language the app was written in and the fallback for
/// phones set to a language the app does not have.
class EnglishStrings extends ShelfStrings {
  const EnglishStrings();

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];

  @override
  AppLanguage get language => AppLanguage.en;

  // ------------------------------------------------------------------ dates

  @override
  String shortDate(CalendarDate date, {CalendarDate? today}) {
    final base = '${_months[date.month - 1]} ${date.day}';
    if (today != null && today.year == date.year) return base;
    return '$base, ${date.year}';
  }

  @override
  String dateWithWeekday(CalendarDate date, {CalendarDate? today}) =>
      '${_weekdays[date.weekday - 1]}, ${shortDate(date, today: today)}';

  @override
  String monthYear(CalendarDate date) =>
      '${_months[date.month - 1]} ${date.year}';

  @override
  String unambiguousDate(CalendarDate date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  @override
  String digestWeekday(CalendarDate date) => _weekdays[date.weekday - 1];

  @override
  String get relativeToday => 'today';

  @override
  String get relativeTomorrow => 'tomorrow';

  @override
  String get relativeYesterday => 'yesterday';

  @override
  String spanDays(int days) => _days(days);

  @override
  String spanMonths(int months) =>
      '$months ${_plural(months, 'month', 'months')}';

  @override
  String spanYears(int years) => '$years ${_plural(years, 'year', 'years')}';

  @override
  String inSpan(String span) => 'in $span';

  @override
  String spanAgo(String span) => '$span ago';

  @override
  String get dayToday => 'Today';

  @override
  String get dayTomorrow => 'Tomorrow';

  @override
  String get dayYesterday => 'Yesterday';

  // -------------------------------------------------------------- durations

  @override
  String duration(ShelfDuration duration) {
    if (duration.isSameDay) return 'same day';
    final amount = duration.amount;
    return switch (duration.unit) {
      DurationUnit.day => _days(amount),
      DurationUnit.week => '$amount ${_plural(amount, 'week', 'weeks')}',
      DurationUnit.month => '$amount ${_plural(amount, 'month', 'months')}',
      DurationUnit.year => '$amount ${_plural(amount, 'year', 'years')}',
    };
  }

  @override
  String durationUnit(DurationUnit unit) => switch (unit) {
    DurationUnit.day => 'days',
    DurationUnit.week => 'weeks',
    DurationUnit.month => 'months',
    DurationUnit.year => 'years',
  };

  // ------------------------------------------------------- the label rules

  @override
  String spotName(StorageSpot spot) => switch (spot) {
    StorageSpot.fridge => 'Fridge',
    StorageSpot.freezer => 'Freezer',
    StorageSpot.pantry => 'Pantry',
    StorageSpot.bathroom => 'Bathroom',
    StorageSpot.medicine => 'Medicine',
    StorageSpot.other => 'Other',
  };

  @override
  String dateOrderName(DateOrder order) => switch (order) {
    DateOrder.dayFirst => 'Day first',
    DateOrder.monthFirst => 'Month first',
    DateOrder.yearFirst => 'Year first',
  };

  @override
  String dateOrderExample(String example) => '$example is 31 December 2026';

  @override
  String dateKindName(DateKind kind) => switch (kind) {
    DateKind.useBy => 'Use by',
    DateKind.expires => 'Expires',
    DateKind.bestBefore => 'Best before',
    DateKind.freezeBy => 'Freeze by',
    DateKind.sellBy => 'Sell by',
    DateKind.displayUntil => 'Display until',
  };

  @override
  String printedOnDay(DateKind kind, String date) =>
      '${dateKindName(kind)} $date';

  @override
  String printedInMonth(DateKind kind, String month) =>
      '${dateKindName(kind)} $month';

  @override
  String printedDaySource(DateKind kind) => '${dateKindName(kind)} date';

  @override
  String printedMonthSource(DateKind kind, String month) =>
      '${dateKindName(kind)} $month (end of month)';

  @override
  String onceOpened(ShelfDuration duration) => duration.isSameDay
      ? 'Same day once opened'
      : '${this.duration(duration)} once opened';

  @override
  String keepsAfterOpening(ShelfDuration duration) => duration.isSameDay
      ? 'Use it up the day it is opened'
      : 'Keeps ${this.duration(duration)} after opening';

  @override
  String openedPlus(String date, ShelfDuration duration) =>
      'Opened $date + ${this.duration(duration)}';

  @override
  String fromPurchase(ShelfDuration duration) => duration.isSameDay
      ? 'Same day as purchase'
      : '${this.duration(duration)} from purchase';

  @override
  String boughtPlus(String? date, ShelfDuration duration) =>
      '${date == null ? 'Bought' : 'Bought $date'} + ${this.duration(duration)}';

  @override
  String get shelfLifeName => 'Shelf life';

  @override
  String shelfLifeNeedsProductionDate(ShelfDuration duration) =>
      'Shelf life ${this.duration(duration)} - add the production date';

  @override
  String madeNeedsShelfLife(String date) => 'Made $date - add the shelf life';

  @override
  String madePlus(String date, ShelfDuration duration) =>
      'Made $date + ${this.duration(duration)}';

  @override
  String madeKeeps(String date, ShelfDuration duration) =>
      'Made $date, keeps ${this.duration(duration)}';

  @override
  String keepsFromProduction(ShelfDuration duration) =>
      'Keeps ${this.duration(duration)} from production';

  @override
  String madeOn(String date) => 'Made $date';

  @override
  String parseNote(ParseNote note) {
    final quote = note.quote;
    switch (note.kind) {
      case ParseNoteKind.ambiguousDate:
        final date = note.date;
        final read = date == null ? '' : ' as ${unambiguousDate(date)}';
        return 'Read "$quote"$read. If that is wrong, change the date order '
            'in Settings.';
      case ParseNoteKind.yearAssumed:
        return 'No year on "$quote", so ${note.date?.year} was assumed.';
      case ParseNoteKind.headingMatched:
        return 'Matched "${note.heading}" with "$quote".';
      case ParseNoteKind.productionDateTaken:
        return 'Took "$quote" as the production date.';
      case ParseNoteKind.shelfLifeWithoutProductionDate:
        final life = note.duration;
        final found = life == null ? 'a shelf life' : 'a shelf life of ${duration(life)}';
        return 'Found $found but no production date. Add it below.';
      case ParseNoteKind.productionDateWithoutShelfLife:
        return 'Found a production date but no shelf life. Add how long it '
            'keeps.';
      case ParseNoteKind.assumedAfterOpening:
        return 'Assumed "$quote" counts from opening.';
      case ParseNoteKind.readAsBestBefore:
        return 'No wording next to "$quote", so it was read as a best-before '
            'date.';
      case ParseNoteKind.ignoredProductionDate:
        return 'Ignored "$quote", which looks like a production date.';
    }
  }

  @override
  String backupProblem(BackupProblem problem) => switch (problem) {
    BackupProblem.notJson => 'This file is not valid JSON.',
    BackupProblem.notShelfLife => 'This is not a Shelf-life backup.',
    BackupProblem.newerVersion =>
      'This backup comes from a newer version of Shelf-life.',
  };

  // ---------------------------------------------------------------- general

  @override
  String get cancel => 'Cancel';

  @override
  String get undo => 'Undo';

  @override
  String get allow => 'Allow';

  @override
  String get more => 'More';

  @override
  String get remove => 'Remove';

  @override
  String get delete => 'Delete';

  @override
  String get discard => 'Discard';

  @override
  String get clear => 'Clear';

  @override
  String get options => 'Options';

  @override
  String get fewerDays => 'Fewer days';

  @override
  String get moreDays => 'More days';

  @override
  String get tapToChange => 'Tap to change';

  // ---------------------------------------------- badges and the date card

  @override
  String get badgeSealed => 'sealed';

  @override
  String get badgeNoDate => 'no date';

  @override
  String badgeUnit(int days) {
    if (days < 0) return 'late';
    if (days == 0) return 'today';
    return _plural(days, 'day', 'days');
  }

  @override
  String get badgeSealedSemantics => 'Starts counting once opened';

  @override
  String badgeSemantics(int days) {
    if (days < 0) return 'Expired ${_days(-days)} ago';
    if (days == 0) return 'Last day today';
    return '${_days(days)} left';
  }

  @override
  String get noDateYet => 'No date yet';

  @override
  String goodUntil(String date) => 'Good until $date';

  @override
  String expiredOn(String date) => 'Expired $date';

  @override
  String ownDateDetail(String relative) => 'Your own date, $relative';

  @override
  String shopDateOnlyDetail(String relative) =>
      'Only a shop date was found, $relative';

  @override
  String lapsedDetail(String relative) => 'Lapsed $relative';

  @override
  String lastGoodDayDetail(String relative) => 'Last good day is $relative';

  @override
  String get countsDownOnceOpened => 'Counts down once opened';

  @override
  String get almostThere => 'Almost there';

  @override
  String get addProductionDateToGetDate =>
      'Add the production date to get a date';

  @override
  String get addShelfLifeToGetDate => 'Add the shelf life to get a date';

  @override
  String get scanOrTypeLabel => 'Scan or type the label, or add a date below';

  // ------------------------------------------------------------- home page

  @override
  String get dailyDigest => 'Daily digest';

  @override
  String get history => 'History';

  @override
  String get settings => 'Settings';

  @override
  String get addItem => 'Add item';

  @override
  String get scanALabel => 'Scan a label';

  @override
  String get scanALabelSubtitle => 'Photograph the dates on the pack';

  @override
  String get readASavedPhoto => 'Read a saved photo';

  @override
  String get typeItIn => 'Type it in';

  @override
  String get sectionExpired => 'Expired';

  @override
  String get sectionToday => 'Last day today';

  @override
  String get sectionTomorrow => 'Tomorrow';

  @override
  String get sectionWithinAWeek => 'Within a week';

  @override
  String get sectionLater => 'Later';

  @override
  String get sectionNeedsADate => 'Needs a date';

  @override
  String get notificationsOffNotice =>
      'Notifications are off, so the daily digest cannot reach you.';

  @override
  String recoveryNotice(String fileName) =>
      'Your saved shelf could not be read, so Shelf-life started a new one. '
      'The old file was kept as $fileName.';

  @override
  String get sealed => 'Sealed';

  @override
  String get yourOwnDate => 'Your own date';

  @override
  String get tapToAddADate => 'Tap to add a date';

  @override
  String get usedUp => 'Used up';

  @override
  String get thrownOut => 'Thrown out';

  @override
  String itemUsedUp(String name) => '$name used up';

  @override
  String itemThrownOut(String name) => '$name thrown out';

  @override
  String get openedToday => 'Opened today';

  @override
  String itemMarkedOpened(String name) => '$name marked opened';

  @override
  String itemOpenedGoodUntil(String name, String date) =>
      '$name opened. Good until $date.';

  @override
  String get digestOff => 'Daily digest is off';

  @override
  String get digestOffHint =>
      'Turn it on in Settings to get one message a day.';

  @override
  String get nothingToReport => 'Nothing to report for now';

  @override
  String nothingInHorizon(int days) =>
      'Nothing reaches its date in the next ${_days(days)}.';

  @override
  String nextDigestToday(String clock) => 'Next digest today at $clock';

  @override
  String nextDigestTomorrow(String clock) => 'Next digest tomorrow at $clock';

  @override
  String nextDigestOn(CalendarDate day, CalendarDate today, String clock) =>
      'Next digest on ${digestDay(day, today)} at $clock';

  @override
  String get emptyShelfTitle => 'Your shelf is empty';

  @override
  String get emptyShelfBody =>
      'Scan a label or type what it says. Shelf-life turns every date on it '
      'into one effective expiry date, and sends one digest a day before '
      'anything lapses.';

  @override
  String get typeItInInstead => 'Type it in instead';

  // ----------------------------------------------------------- item editor

  @override
  String get noTextFound =>
      'No text found. Try again closer to the dates, or type them in.';

  @override
  String get noDatesFound =>
      'Read the label, but found no dates. Check the text below.';

  @override
  String couldNotReadPhoto(String detail) => 'Could not read the photo: $detail';

  @override
  String get boughtOnHelp => 'Bought on';

  @override
  String get openedOnHelp => 'Opened on';

  @override
  String get goodUntilHelp => 'Good until';

  @override
  String get giveItAName => 'Give it a name';

  @override
  String couldNotSave(String error) => 'Could not save: $error';

  @override
  String deleteItemTitle(String name) => 'Delete $name?';

  @override
  String get deleteItemMessage =>
      'It will be removed for good, without going to History.';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesMessage => 'Your edits to this item will be lost.';

  @override
  String get editItem => 'Edit item';

  @override
  String get markUsedUp => 'Mark used up';

  @override
  String get markThrownOut => 'Mark thrown out';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameHint => 'Greek yogurt, sunscreen, soy sauce';

  @override
  String get labelHeading => 'Label';

  @override
  String get labelFieldLabel => 'What the label says';

  @override
  String get labelFieldHint =>
      'Best before 12 MAR 2027\nOnce opened use within 5 days\n'
      '生产日期 2026-06-01 保质期 12个月';

  @override
  String get scanLabel => 'Scan label';

  @override
  String get fromPhoto => 'From photo';

  @override
  String get addDateOrShelfLife => 'Add a date or shelf life';

  @override
  String get datesHeading => 'Dates';

  @override
  String get bought => 'Bought';

  @override
  String get opened => 'Opened';

  @override
  String get stillSealed => 'Still sealed';

  @override
  String openedTapToChange(String date) =>
      '$date. Tap the date to change it.';

  @override
  String get changeOpeningDate => 'Change opening date';

  @override
  String get reminderHeading => 'Reminder';

  @override
  String get useMyOwnDate => 'Use my own date';

  @override
  String myOwnDate(String date) => 'My own date: $date';

  @override
  String get ownDateSubtitle =>
      'Replaces the label dates, for example after freezing';

  @override
  String get backToLabelDates => 'Go back to the label dates';

  @override
  String get notesLabel => 'Notes';

  @override
  String addedOn(String date) => 'Added $date';

  @override
  String get saveItem => 'Save item';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get tapToAddProductionDate => 'Tap to add the production date';

  @override
  String get tapToAddShelfLife => 'Tap to add how long it keeps';

  @override
  String fromTheLabel(String snippet) => 'From the label: "$snippet"';

  @override
  String get addedByYou => 'Added by you';

  @override
  String leadDaysTitle(int days) => days == 0
      ? 'In the digest on the day itself'
      : 'In the digest from ${_days(days)} before';

  @override
  String get appDefault => 'App default';

  @override
  String get justForThisItem => 'Just for this item';

  // ------------------------------------------------------------ rule sheet

  @override
  String get ruleTypePrinted => 'Printed date';

  @override
  String get ruleTypeOpening => 'Once opened';

  @override
  String get ruleTypeShelfLife => 'Shelf life';

  @override
  String get ruleTypePurchase => 'From purchase';

  @override
  String get addARule => 'Add a rule';

  @override
  String get editRule => 'Edit rule';

  @override
  String get anyDayInMonth => 'Any day in the month';

  @override
  String get dateOnLabel => 'Date on the label';

  @override
  String get productionDateHelp => 'Production date';

  @override
  String get keepsOnceOpenedPrompt => 'How long it keeps once opened';

  @override
  String get keepsFromPurchasePrompt =>
      'How long it keeps from the day you bought it';

  @override
  String get shelfLifePrompt => 'Shelf life (保质期)';

  @override
  String get chooseProductionDate => 'Choose the production date';

  @override
  String get productionDateHint => '生产日期, MFG or "packed on"';

  @override
  String get addRule => 'Add rule';

  @override
  String get updateRule => 'Update rule';

  @override
  String get shopDatesNote =>
      'Shop dates only count when the label has no other date.';

  @override
  String get monthOnly => 'Month only';

  @override
  String get monthOnlySubtitle =>
      'For dates like "EXP 03/2027", which run to the end of the month';

  @override
  String get amount => 'Amount';

  // -------------------------------------------------------------- settings

  @override
  String get languageHeading => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String languageSystemChoice(String nativeName) =>
      'System default ($nativeName)';

  @override
  String get languageNote =>
      'Labels are read in every supported language, whichever you pick here.';

  @override
  String languageName(AppLanguage language) => switch (language) {
    AppLanguage.system => 'System default',
    AppLanguage.en => 'English',
    AppLanguage.fr => 'French',
    AppLanguage.zh => 'Chinese (Simplified)',
    AppLanguage.ja => 'Japanese',
  };

  @override
  String get sendDailyDigest => 'Send a daily digest';

  @override
  String get sendDailyDigestSubtitle =>
      'At most one message a day, and only when something is close to its '
      'date';

  @override
  String get time => 'Time';

  @override
  String get warnMe => 'Warn me';

  @override
  String warnMeSubtitle(int days) => days == 0
      ? 'On the last day only'
      : '${_days(days)} before, and on the day';

  @override
  String get notificationsBlocked => 'Notifications are blocked';

  @override
  String get notificationsBlockedSubtitle =>
      'Allow them so the digest can reach you';

  @override
  String get sendTestDigest => 'Send a test digest';

  @override
  String get sendTestDigestSubtitle => "Posts today's digest now";

  @override
  String get testDigestSent => 'Test digest sent';

  @override
  String get readingLabelsHeading => 'Reading labels';

  @override
  String get dateOrderExplainer =>
      'How to read all-number dates such as 03/04/2027, where either part '
      'could be the month.';

  @override
  String get yourDataHeading => 'Your data';

  @override
  String get exportBackup => 'Export a backup';

  @override
  String get exportBackupSubtitle => 'Save every item and setting as one file';

  @override
  String get importBackup => 'Import a backup';

  @override
  String get importBackupSubtitle => 'Merge or restore a Shelf-life backup file';

  @override
  String historyCount(int count) => '$count used up or thrown out';

  @override
  String get aboutHeading => 'About';

  @override
  String get staysOnPhone => 'Everything stays on this phone';

  @override
  String get staysOnPhoneBody =>
      'No account and no internet access. Labels are read on the device, and '
      'backups go only where you save them.';

  @override
  String get aboutBody =>
      'The effective date is the earliest of every rule on the label: printed '
      'dates, time once opened, and production date plus shelf life.';

  // ---------------------------------------------------------------- backup

  @override
  String get saveBackupDialogTitle => 'Save Shelf-life backup';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String couldNotSaveBackup(String error) => 'Could not save the backup: $error';

  @override
  String get chooseBackupDialogTitle => 'Choose a Shelf-life backup';

  @override
  String couldNotOpenFile(String error) => 'Could not open the file: $error';

  @override
  String get importBackupTitle => 'Import backup';

  @override
  String get importBackupExplainer =>
      'Merge adds the backup to what is here, keeping the newer copy of any '
      'item in both. Replace swaps your shelf and settings for the backup.';

  @override
  String get replace => 'Replace';

  @override
  String get merge => 'Merge';

  @override
  String restoredItems(int count) => 'Restored ${_items(count)} from the backup';

  @override
  String mergedItems(int added, int updated) =>
      'Added ${_items(added)} and updated $updated';

  // ----------------------------------------------------------- digest page

  @override
  String digestExplainer(String time, int leadDays) {
    final window = leadDays == 0 ? '' : ' within ${_days(leadDays)}';
    return 'One message at $time on days when something reaches its date'
        '$window, or lapsed the day before. Quiet days get no message.';
  }

  @override
  String get digestTurnedOff => 'The digest is turned off';

  @override
  String get turnItOnInSettings => 'Turn it on in Settings.';

  @override
  String get nothingScheduled => 'Nothing scheduled';

  @override
  String get couldNotSchedule => 'Could not schedule notifications';

  @override
  String get todaysDigestSent => "Today's digest sent";

  @override
  String get sendNow => 'Send now';

  // --------------------------------------------------------------- history

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryTitle => 'Clear history?';

  @override
  String clearHistoryMessage(int count) => count == 1
      ? 'The used up or thrown out item will be deleted for good.'
      : 'All $count used up and thrown out items will be deleted for good.';

  @override
  String get historyEmpty => 'Items you mark used up or thrown out appear here.';

  @override
  String historySummary(int used, int thrownOut) =>
      '$used used up, $thrownOut thrown out';

  @override
  String historyLine({
    required bool used,
    required String date,
    required String spot,
  }) => '${used ? 'Used up' : 'Thrown out'} $date · $spot';

  @override
  String backOnShelf(String name) => '$name is back on the shelf';

  @override
  String get putBackOnShelf => 'Put back on the shelf';

  @override
  String get deleteForGood => 'Delete for good';

  // ---------------------------------------------------- digest notification

  @override
  String expiresToday(String name) => '$name expires today';

  @override
  String countExpireToday(int count) =>
      '${_items(count)} ${_plural(count, 'expires', 'expire')} today';

  @override
  String expiresRelative(String name, String relative) =>
      '$name expires $relative';

  @override
  String countExpireSoon(int count) =>
      '${_items(count)} ${_plural(count, 'expires', 'expire')} soon';

  @override
  String expiredYesterday(String name) => '$name expired yesterday';

  @override
  String countExpiredYesterday(int count) =>
      '${_items(count)} expired yesterday';

  @override
  String get summaryExpired => 'Expired';

  @override
  String summaryGroup(String label, List<String> names) =>
      '$label: ${names.join(', ')}';

  @override
  String alreadyExpired(int count) => '$count already expired';

  @override
  String get lineExpiredYesterday => 'Expired yesterday';

  @override
  String moreAlreadyExpired(int count) =>
      '$count more already expired - check your shelf';

  @override
  String testDigestNothingTitle(int leadDays) {
    if (leadDays == 0) return 'Nothing expires today';
    if (leadDays == 1) return 'Nothing expires in the next day';
    return 'Nothing expires in the next $leadDays days';
  }

  @override
  String get testDigestNothingBody =>
      'Shelf-life will message you when something is close.';

  @override
  String get digestChannelDescription =>
      'One message a day listing what is about to expire.';
}
