import '../data/shelf_store.dart' show BackupProblem;
import '../domain/calendar_date.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';
import 'shelf_strings.dart';

String _quote(String text) => '「$text」';

/// Japanese. Date kinds use the terms printed on Japanese labels: 消費期限
/// (use by, for safety) and 賞味期限 (best before, for quality) are kept
/// apart, and 使用期限 covers medicines and cosmetics. "Shelf" is rendered
/// as 在庫 and the digest as 毎日のまとめ. Japanese has no plural forms.
class JapaneseStrings extends ShelfStrings {
  const JapaneseStrings();

  static const List<String> _weekdays = [
    '月', '火', '水', '木', '金', '土', '日', //
  ];

  @override
  AppLanguage get language => AppLanguage.ja;

  // ------------------------------------------------------------------ dates

  @override
  String shortDate(CalendarDate date, {CalendarDate? today}) {
    final base = '${date.month}月${date.day}日';
    if (today != null && today.year == date.year) return base;
    return '${date.year}年$base';
  }

  @override
  String dateWithWeekday(CalendarDate date, {CalendarDate? today}) =>
      '${shortDate(date, today: today)}(${_weekdays[date.weekday - 1]})';

  @override
  String monthYear(CalendarDate date) => '${date.year}年${date.month}月';

  @override
  String unambiguousDate(CalendarDate date) =>
      '${date.year}年${date.month}月${date.day}日';

  @override
  String digestWeekday(CalendarDate date) => '${_weekdays[date.weekday - 1]}曜';

  @override
  String get relativeToday => '今日';

  @override
  String get relativeTomorrow => '明日';

  @override
  String get relativeYesterday => '昨日';

  @override
  String spanDays(int days) => '$days日';

  @override
  String spanMonths(int months) => '$monthsか月';

  @override
  String spanYears(int years) => '$years年';

  @override
  String inSpan(String span) => '$span後';

  @override
  String spanAgo(String span) => '$span前';

  @override
  String get dayToday => '今日';

  @override
  String get dayTomorrow => '明日';

  @override
  String get dayYesterday => '昨日';

  // -------------------------------------------------------------- durations

  @override
  String duration(ShelfDuration duration) {
    if (duration.isSameDay) return '当日';
    final amount = duration.amount;
    return switch (duration.unit) {
      DurationUnit.day => '$amount日',
      DurationUnit.week => '$amount週間',
      DurationUnit.month => '$amountか月',
      DurationUnit.year => '$amount年',
    };
  }

  @override
  String durationUnit(DurationUnit unit) => switch (unit) {
    DurationUnit.day => '日',
    DurationUnit.week => '週間',
    DurationUnit.month => 'か月',
    DurationUnit.year => '年',
  };

  // ------------------------------------------------------- the label rules

  @override
  String spotName(StorageSpot spot) => switch (spot) {
    StorageSpot.fridge => '冷蔵庫',
    StorageSpot.freezer => '冷凍庫',
    StorageSpot.pantry => 'パントリー',
    StorageSpot.bathroom => '洗面所',
    StorageSpot.medicine => '薬箱',
    StorageSpot.other => 'その他',
  };

  @override
  String dateOrderName(DateOrder order) => switch (order) {
    DateOrder.dayFirst => '日/月/年',
    DateOrder.monthFirst => '月/日/年',
    DateOrder.yearFirst => '年/月/日',
  };

  @override
  String dateOrderExample(String example) => '$example は 2026年12月31日';

  @override
  String dateKindName(DateKind kind) => switch (kind) {
    DateKind.useBy => '消費期限',
    DateKind.expires => '使用期限',
    DateKind.bestBefore => '賞味期限',
    DateKind.freezeBy => '冷凍期限',
    DateKind.sellBy => '販売期限',
    DateKind.displayUntil => '陳列期限',
  };

  @override
  String printedOnDay(DateKind kind, String date) =>
      '${dateKindName(kind)} $date';

  @override
  String printedInMonth(DateKind kind, String month) =>
      '${dateKindName(kind)} $month末';

  @override
  String printedDaySource(DateKind kind) => dateKindName(kind);

  /// 「3月末」 already says that the date runs to the end of the month.
  @override
  String printedMonthSource(DateKind kind, String month) =>
      printedInMonth(kind, month);

  @override
  String onceOpened(ShelfDuration duration) =>
      duration.isSameDay ? '開封当日' : '開封後${this.duration(duration)}';

  @override
  String keepsAfterOpening(ShelfDuration duration) => duration.isSameDay
      ? '開封したその日のうちに'
      : '開封後${this.duration(duration)}もちます';

  @override
  String openedPlus(String date, ShelfDuration duration) =>
      '$date開封 + ${this.duration(duration)}';

  @override
  String fromPurchase(ShelfDuration duration) =>
      duration.isSameDay ? '購入当日' : '購入後${this.duration(duration)}';

  @override
  String boughtPlus(String? date, ShelfDuration duration) =>
      '${date == null ? '購入' : '$date購入'} + ${this.duration(duration)}';

  @override
  String get shelfLifeName => '保存期間';

  @override
  String shelfLifeNeedsProductionDate(ShelfDuration duration) =>
      '保存期間${this.duration(duration)}（製造日を追加してください）';

  @override
  String madeNeedsShelfLife(String date) => '$date製造（保存期間を追加してください）';

  @override
  String madePlus(String date, ShelfDuration duration) =>
      '$date製造 + ${this.duration(duration)}';

  @override
  String madeKeeps(String date, ShelfDuration duration) =>
      '$date製造、保存期間${this.duration(duration)}';

  @override
  String keepsFromProduction(ShelfDuration duration) =>
      '製造日から${this.duration(duration)}';

  @override
  String madeOn(String date) => '$date製造';

  @override
  String parseNote(ParseNote note) {
    final quoted = _quote(note.quote);
    switch (note.kind) {
      case ParseNoteKind.ambiguousDate:
        final date = note.date;
        final read = date == null ? '日付の順序の設定どおり' : unambiguousDate(date);
        return '$quotedを$readと読み取りました。違う場合は、設定で日付の順序を変更してください。';
      case ParseNoteKind.yearAssumed:
        return '$quotedに年の表示がないため、${note.date?.year}年としました。';
      case ParseNoteKind.headingMatched:
        return '${_quote(note.heading)}を$quotedと対応付けました。';
      case ParseNoteKind.productionDateTaken:
        return '$quotedを製造日としました。';
      case ParseNoteKind.shelfLifeWithoutProductionDate:
        final life = note.duration;
        final found = life == null ? '' : '（${duration(life)}）';
        return '保存期間$foundはありますが、製造日がありません。下で追加してください。';
      case ParseNoteKind.productionDateWithoutShelfLife:
        return '製造日はありますが、保存期間がありません。どのくらいもつかを追加してください。';
      case ParseNoteKind.assumedAfterOpening:
        return '$quotedは開封時から数えるものとしました。';
      case ParseNoteKind.readAsBestBefore:
        return '$quotedの近くに表示がないため、賞味期限として読み取りました。';
      case ParseNoteKind.ignoredProductionDate:
        return '$quotedは製造日と思われるため、使いませんでした。';
    }
  }

  @override
  String backupProblem(BackupProblem problem) => switch (problem) {
    BackupProblem.notJson => 'このファイルは正しい JSON ではありません。',
    BackupProblem.notShelfLife => 'Shelf-life のバックアップではありません。',
    BackupProblem.newerVersion =>
      'このバックアップは新しいバージョンの Shelf-life で作成されています。',
  };

  // ---------------------------------------------------------------- general

  @override
  String get cancel => 'キャンセル';

  @override
  String get undo => '元に戻す';

  @override
  String get allow => '許可';

  @override
  String get more => 'その他';

  @override
  String get remove => '外す';

  @override
  String get delete => '削除';

  @override
  String get discard => '破棄';

  @override
  String get clear => '消去';

  @override
  String get options => 'オプション';

  @override
  String get fewerDays => '日数を減らす';

  @override
  String get moreDays => '日数を増やす';

  @override
  String get tapToChange => 'タップして変更';

  // ---------------------------------------------- badges and the date card

  @override
  String get badgeSealed => '未開封';

  @override
  String get badgeNoDate => '日付なし';

  @override
  String badgeUnit(int days) {
    if (days < 0) return '超過';
    if (days == 0) return '今日';
    return '日';
  }

  @override
  String get badgeSealedSemantics => '開封するとカウント開始';

  @override
  String badgeSemantics(int days) {
    if (days < 0) return '期限切れから${-days}日';
    if (days == 0) return '今日が最終日';
    return 'あと$days日';
  }

  @override
  String get noDateYet => 'まだ日付がありません';

  @override
  String goodUntil(String date) => '$dateまで';

  @override
  String expiredOn(String date) => '$dateに期限切れ';

  @override
  String ownDateDetail(String relative) => '自分で決めた日付（$relative）';

  @override
  String shopDateOnlyDetail(String relative) => '販売・陳列向けの日付のみ（$relative）';

  @override
  String lapsedDetail(String relative) => '$relativeに期限切れ';

  @override
  String lastGoodDayDetail(String relative) => '最終日は$relative';

  @override
  String get countsDownOnceOpened => '開封後にカウント開始';

  @override
  String get almostThere => 'あと少しです';

  @override
  String get addProductionDateToGetDate => '製造日を追加すると期限がわかります';

  @override
  String get addShelfLifeToGetDate => '保存期間を追加すると期限がわかります';

  @override
  String get scanOrTypeLabel => 'ラベルをスキャンまたは入力するか、下で日付を追加してください';

  // ------------------------------------------------------------- home page

  @override
  String get dailyDigest => '毎日のまとめ';

  @override
  String get history => '履歴';

  @override
  String get settings => '設定';

  @override
  String get addItem => 'アイテムを追加';

  @override
  String get scanALabel => 'ラベルをスキャン';

  @override
  String get scanALabelSubtitle => 'パッケージの日付を撮影します';

  @override
  String get readASavedPhoto => '保存した写真から読み取る';

  @override
  String get typeItIn => '入力する';

  @override
  String get sectionExpired => '期限切れ';

  @override
  String get sectionToday => '今日が最終日';

  @override
  String get sectionTomorrow => '明日';

  @override
  String get sectionWithinAWeek => '1週間以内';

  @override
  String get sectionLater => 'それ以降';

  @override
  String get sectionNeedsADate => '日付が必要';

  @override
  String get notificationsOffNotice => '通知がオフのため、毎日のまとめが届きません。';

  @override
  String recoveryNotice(String fileName) =>
      '保存された在庫を読み込めなかったため、Shelf-life は新しく作り直しました。'
      '元のファイルは $fileName として残してあります。';

  @override
  String get sealed => '未開封';

  @override
  String get yourOwnDate => '自分で決めた日付';

  @override
  String get tapToAddADate => 'タップして日付を追加';

  @override
  String get usedUp => '使い切り';

  @override
  String get thrownOut => '廃棄';

  @override
  String itemUsedUp(String name) => '$nameを使い切りにしました';

  @override
  String itemThrownOut(String name) => '$nameを廃棄にしました';

  @override
  String get openedToday => '今日開封した';

  @override
  String itemMarkedOpened(String name) => '$nameを開封済みにしました';

  @override
  String itemOpenedGoodUntil(String name, String date) =>
      '$nameを開封しました。$dateまで使えます。';

  @override
  String get digestOff => '毎日のまとめはオフです';

  @override
  String get digestOffHint => '設定でオンにすると、1日1通お知らせが届きます。';

  @override
  String get nothingToReport => '今のところお知らせはありません';

  @override
  String nothingInHorizon(int days) => '今後$days日間に期限を迎えるものはありません。';

  @override
  String nextDigestToday(String clock) => '次のまとめ：今日 $clock';

  @override
  String nextDigestTomorrow(String clock) => '次のまとめ：明日 $clock';

  @override
  String nextDigestOn(CalendarDate day, CalendarDate today, String clock) =>
      '次のまとめ：${dateWithWeekday(day, today: today)} $clock';

  @override
  String get emptyShelfTitle => '在庫はまだ空です';

  @override
  String get emptyShelfBody =>
      'ラベルをスキャンするか、書いてある内容を入力してください。Shelf-life がラベルの'
      'すべての日付を1つの期限にまとめ、期限が切れる前に1日1回お知らせします。';

  @override
  String get typeItInInstead => '手入力する';

  // ----------------------------------------------------------- item editor

  @override
  String get noTextFound => '文字が見つかりませんでした。日付に近づけて撮り直すか、入力してください。';

  @override
  String get noDatesFound => 'ラベルは読み取れましたが、日付が見つかりませんでした。下の文字を確認してください。';

  @override
  String couldNotReadPhoto(String detail) => '写真を読み取れませんでした：$detail';

  @override
  String get boughtOnHelp => '購入日';

  @override
  String get openedOnHelp => '開封日';

  @override
  String get goodUntilHelp => '期限日';

  @override
  String get giveItAName => '名前を入力してください';

  @override
  String couldNotSave(String error) => '保存できませんでした：$error';

  @override
  String deleteItemTitle(String name) => '${_quote(name)}を削除しますか？';

  @override
  String get deleteItemMessage => '履歴に残さず完全に削除されます。';

  @override
  String get discardChangesTitle => '変更を破棄しますか？';

  @override
  String get discardChangesMessage => 'このアイテムへの変更は失われます。';

  @override
  String get editItem => 'アイテムを編集';

  @override
  String get markUsedUp => '使い切りにする';

  @override
  String get markThrownOut => '廃棄にする';

  @override
  String get nameLabel => '名前';

  @override
  String get nameHint => 'ギリシャヨーグルト、日焼け止め、醤油';

  @override
  String get labelHeading => 'ラベル';

  @override
  String get labelFieldLabel => 'ラベルの表示内容';

  @override
  String get labelFieldHint =>
      '賞味期限 2027.03.12\n消費期限 26.12.24\n開封後は5日以内にお召し上がりください';

  @override
  String get scanLabel => 'スキャン';

  @override
  String get fromPhoto => '写真から';

  @override
  String get addDateOrShelfLife => '日付や保存期間を追加';

  @override
  String get datesHeading => '日付';

  @override
  String get bought => '購入日';

  @override
  String get opened => '開封';

  @override
  String get stillSealed => 'まだ開封していません';

  @override
  String openedTapToChange(String date) => '$date。日付をタップして変更できます。';

  @override
  String get changeOpeningDate => '開封日を変更';

  @override
  String get reminderHeading => 'リマインダー';

  @override
  String get useMyOwnDate => '自分で日付を決める';

  @override
  String myOwnDate(String date) => '自分で決めた日付：$date';

  @override
  String get ownDateSubtitle => 'ラベルの日付の代わりに使います（冷凍したときなど）';

  @override
  String get backToLabelDates => 'ラベルの日付に戻す';

  @override
  String get notesLabel => 'メモ';

  @override
  String addedOn(String date) => '$dateに追加';

  @override
  String get saveItem => '保存';

  @override
  String get saveChanges => '変更を保存';

  @override
  String get tapToAddProductionDate => 'タップして製造日を追加';

  @override
  String get tapToAddShelfLife => 'タップして保存期間を追加';

  @override
  String fromTheLabel(String snippet) => 'ラベルより：${_quote(snippet)}';

  @override
  String get addedByYou => '手動で追加';

  @override
  String leadDaysTitle(int days) =>
      days == 0 ? '当日のまとめにだけ表示' : '$days日前からまとめに表示';

  @override
  String get appDefault => 'アプリの既定';

  @override
  String get justForThisItem => 'このアイテムのみ';

  // ------------------------------------------------------------ rule sheet

  @override
  String get ruleTypePrinted => '印字された日付';

  @override
  String get ruleTypeOpening => '開封後';

  @override
  String get ruleTypeShelfLife => '保存期間';

  @override
  String get ruleTypePurchase => '購入後';

  @override
  String get addARule => 'ルールを追加';

  @override
  String get editRule => 'ルールを編集';

  @override
  String get anyDayInMonth => 'その月のどの日でも';

  @override
  String get dateOnLabel => 'ラベルの日付';

  @override
  String get productionDateHelp => '製造日';

  @override
  String get keepsOnceOpenedPrompt => '開封後にもつ期間';

  @override
  String get keepsFromPurchasePrompt => '購入日からもつ期間';

  @override
  String get shelfLifePrompt => '保存期間（保质期）';

  @override
  String get chooseProductionDate => '製造日を選ぶ';

  @override
  String get productionDateHint => '製造年月日、MFG、生产日期など';

  @override
  String get addRule => '追加';

  @override
  String get updateRule => '更新';

  @override
  String get shopDatesNote => '販売・陳列向けの日付は、ほかに日付がないときだけ使います。';

  @override
  String get monthOnly => '月のみ';

  @override
  String get monthOnlySubtitle => '${_quote('EXP 03/2027')}のような日付用。月末まで有効です';

  @override
  String get amount => '数';

  // -------------------------------------------------------------- settings

  @override
  String get languageHeading => '言語';

  @override
  String get languageSystemDefault => 'システムのデフォルト';

  @override
  String languageSystemChoice(String nativeName) => 'システムのデフォルト（$nativeName）';

  @override
  String get languageNote => 'ここで選んだ言語にかかわらず、対応するすべての言語のラベルを読み取ります。';

  @override
  String languageName(AppLanguage language) => switch (language) {
    AppLanguage.system => 'システムのデフォルト',
    AppLanguage.en => '英語',
    AppLanguage.fr => 'フランス語',
    AppLanguage.zh => '中国語（簡体字）',
    AppLanguage.ja => '日本語',
  };

  @override
  String get sendDailyDigest => '毎日のまとめを送る';

  @override
  String get sendDailyDigestSubtitle => '1日1通まで。期限が近いものがあるときだけ届きます';

  @override
  String get time => '時刻';

  @override
  String get warnMe => '通知のタイミング';

  @override
  String warnMeSubtitle(int days) =>
      days == 0 ? '最終日のみ' : '$days日前から当日まで';

  @override
  String get notificationsBlocked => '通知がブロックされています';

  @override
  String get notificationsBlockedSubtitle => 'まとめを受け取るには通知を許可してください';

  @override
  String get sendTestDigest => 'テスト通知を送る';

  @override
  String get sendTestDigestSubtitle => '今日のまとめを今すぐ送ります';

  @override
  String get testDigestSent => 'テスト通知を送りました';

  @override
  String get readingLabelsHeading => 'ラベルの読み取り';

  @override
  String get dateOrderExplainer =>
      '03/04/2027 のように、どちらが月かわからない数字だけの日付の読み方です。';

  @override
  String get yourDataHeading => 'データ';

  @override
  String get exportBackup => 'バックアップを書き出す';

  @override
  String get exportBackupSubtitle => 'すべてのアイテムと設定を1つのファイルに保存します';

  @override
  String get importBackup => 'バックアップを読み込む';

  @override
  String get importBackupSubtitle => 'Shelf-life のバックアップを統合または復元します';

  @override
  String historyCount(int count) => '使い切り・廃棄 $count件';

  @override
  String get aboutHeading => 'このアプリについて';

  @override
  String get staysOnPhone => 'データはすべてこの端末の中に';

  @override
  String get staysOnPhoneBody =>
      'アカウント不要で、インターネットにも接続しません。ラベルは端末上で読み取り、'
      'バックアップは保存先に選んだ場所にだけ置かれます。';

  @override
  String get aboutBody =>
      '最終的な期限は、ラベルにあるすべてのルールのうち最も早い日付です。'
      '印字された日付、開封後の期間、製造日＋保存期間が対象です。';

  // ---------------------------------------------------------------- backup

  @override
  String get saveBackupDialogTitle => 'Shelf-life のバックアップを保存';

  @override
  String get backupSaved => 'バックアップを保存しました';

  @override
  String couldNotSaveBackup(String error) => 'バックアップを保存できませんでした：$error';

  @override
  String get chooseBackupDialogTitle => 'Shelf-life のバックアップを選択';

  @override
  String couldNotOpenFile(String error) => 'ファイルを開けませんでした：$error';

  @override
  String get importBackupTitle => 'バックアップの読み込み';

  @override
  String get importBackupExplainer =>
      '「統合」はバックアップを今の内容に追加し、両方にあるアイテムは新しい方を残します。'
      '「置き換え」は在庫と設定をバックアップの内容に入れ替えます。';

  @override
  String get replace => '置き換え';

  @override
  String get merge => '統合';

  @override
  String restoredItems(int count) => 'バックアップから$count件を復元しました';

  @override
  String mergedItems(int added, int updated) => '$added件を追加、$updated件を更新しました';

  // ----------------------------------------------------------- digest page

  @override
  String digestExplainer(String time, int leadDays) {
    final window = leadDays == 0 ? '当日が期限のもの' : '$leadDays日以内に期限を迎えるもの';
    return '$window、または前日に期限が切れたものがある日だけ、$time に1通お知らせします。'
        '何もない日は通知しません。';
  }

  @override
  String get digestTurnedOff => 'まとめはオフになっています';

  @override
  String get turnItOnInSettings => '設定でオンにしてください。';

  @override
  String get nothingScheduled => '予定はありません';

  @override
  String get couldNotSchedule => '通知を予約できませんでした';

  @override
  String get todaysDigestSent => '今日のまとめを送りました';

  @override
  String get sendNow => '今すぐ送る';

  // --------------------------------------------------------------- history

  @override
  String get clearHistory => '履歴を消去';

  @override
  String get clearHistoryTitle => '履歴を消去しますか？';

  @override
  String clearHistoryMessage(int count) =>
      '使い切り・廃棄したアイテム$count件をすべて完全に削除します。';

  @override
  String get historyEmpty => '使い切り・廃棄にしたアイテムがここに表示されます。';

  @override
  String historySummary(int used, int thrownOut) =>
      '使い切り$used件、廃棄$thrownOut件';

  @override
  String historyLine({
    required bool used,
    required String date,
    required String spot,
  }) => '$dateに${used ? '使い切り' : '廃棄'} · $spot';

  @override
  String backOnShelf(String name) => '$nameを在庫に戻しました';

  @override
  String get putBackOnShelf => '在庫に戻す';

  @override
  String get deleteForGood => '完全に削除';

  // ---------------------------------------------------- digest notification

  @override
  String expiresToday(String name) => '$nameの期限は今日です';

  @override
  String countExpireToday(int count) => '今日が期限のものが$count件あります';

  @override
  String expiresRelative(String name, String relative) =>
      '$nameの期限は$relativeです';

  @override
  String countExpireSoon(int count) => '期限が近いものが$count件あります';

  @override
  String expiredYesterday(String name) => '$nameの期限は昨日まででした';

  @override
  String countExpiredYesterday(int count) => '昨日で期限が切れたものが$count件あります';

  @override
  String get summaryExpired => '期限切れ';

  @override
  String summaryGroup(String label, List<String> names) =>
      '$label：${names.join('、')}';

  @override
  String alreadyExpired(int count) => 'ほかに期限切れ$count件';

  @override
  String get lineExpiredYesterday => '昨日で期限切れ';

  @override
  String moreAlreadyExpired(int count) => 'ほかに$count件が期限切れです。在庫を確認してください';

  @override
  String testDigestNothingTitle(int leadDays) =>
      leadDays == 0 ? '今日が期限のものはありません' : '今後$leadDays日以内に期限を迎えるものはありません';

  @override
  String get testDigestNothingBody => '期限が近づくと Shelf-life がお知らせします。';

  @override
  String get digestChannelDescription => '期限が近いものを1日1回まとめてお知らせします。';
}
