import '../data/shelf_store.dart' show BackupProblem;
import '../domain/calendar_date.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';
import 'shelf_strings.dart';

String _quote(String text) => '“$text”';

/// Simplified Chinese. Date kinds use the wording printed on mainland
/// labels (保质期至, 有效期至), "shelf" is rendered as 库存 and the digest as
/// 每日摘要. Chinese has no plural forms.
class ChineseStrings extends ShelfStrings {
  const ChineseStrings();

  static const List<String> _weekdays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日', //
  ];

  @override
  AppLanguage get language => AppLanguage.zh;

  // ------------------------------------------------------------------ dates

  @override
  String shortDate(CalendarDate date, {CalendarDate? today}) {
    final base = '${date.month}月${date.day}日';
    if (today != null && today.year == date.year) return base;
    return '${date.year}年$base';
  }

  @override
  String dateWithWeekday(CalendarDate date, {CalendarDate? today}) =>
      '${shortDate(date, today: today)} ${_weekdays[date.weekday - 1]}';

  @override
  String monthYear(CalendarDate date) => '${date.year}年${date.month}月';

  @override
  String unambiguousDate(CalendarDate date) =>
      '${date.year}年${date.month}月${date.day}日';

  @override
  String digestWeekday(CalendarDate date) => _weekdays[date.weekday - 1];

  @override
  String get relativeToday => '今天';

  @override
  String get relativeTomorrow => '明天';

  @override
  String get relativeYesterday => '昨天';

  @override
  String spanDays(int days) => '$days天';

  @override
  String spanMonths(int months) => '$months个月';

  @override
  String spanYears(int years) => '$years年';

  @override
  String inSpan(String span) => '$span后';

  @override
  String spanAgo(String span) => '$span前';

  @override
  String get dayToday => '今天';

  @override
  String get dayTomorrow => '明天';

  @override
  String get dayYesterday => '昨天';

  // -------------------------------------------------------------- durations

  @override
  String duration(ShelfDuration duration) {
    if (duration.isSameDay) return '当天';
    final amount = duration.amount;
    return switch (duration.unit) {
      DurationUnit.day => '$amount天',
      DurationUnit.week => '$amount周',
      DurationUnit.month => '$amount个月',
      DurationUnit.year => '$amount年',
    };
  }

  @override
  String durationUnit(DurationUnit unit) => switch (unit) {
    DurationUnit.day => '天',
    DurationUnit.week => '周',
    DurationUnit.month => '个月',
    DurationUnit.year => '年',
  };

  // ------------------------------------------------------- the label rules

  @override
  String spotName(StorageSpot spot) => switch (spot) {
    StorageSpot.fridge => '冷藏',
    StorageSpot.freezer => '冷冻',
    StorageSpot.pantry => '橱柜',
    StorageSpot.bathroom => '浴室',
    StorageSpot.medicine => '药箱',
    StorageSpot.other => '其他',
  };

  @override
  String dateOrderName(DateOrder order) => switch (order) {
    DateOrder.dayFirst => '日/月/年',
    DateOrder.monthFirst => '月/日/年',
    DateOrder.yearFirst => '年/月/日',
  };

  @override
  String dateOrderExample(String example) => '$example 表示 2026年12月31日';

  @override
  String dateKindName(DateKind kind) => switch (kind) {
    DateKind.useBy => '食用期限',
    DateKind.expires => '有效期至',
    DateKind.bestBefore => '保质期至',
    DateKind.freezeBy => '冷冻期限',
    DateKind.sellBy => '销售期限',
    DateKind.displayUntil => '陈列期限',
  };

  @override
  String printedOnDay(DateKind kind, String date) => switch (kind) {
    DateKind.useBy => '$date前食用',
    DateKind.expires => '有效期至$date',
    DateKind.bestBefore => '保质期至$date',
    DateKind.freezeBy => '$date前冷冻',
    DateKind.sellBy => '$date前销售',
    DateKind.displayUntil => '陈列至$date',
  };

  @override
  String printedInMonth(DateKind kind, String month) => switch (kind) {
    DateKind.useBy => '$month底前食用',
    DateKind.expires => '有效期至$month底',
    DateKind.bestBefore => '保质期至$month底',
    DateKind.freezeBy => '$month底前冷冻',
    DateKind.sellBy => '$month底前销售',
    DateKind.displayUntil => '陈列至$month底',
  };

  @override
  String printedDaySource(DateKind kind) => switch (kind) {
    DateKind.useBy => '食用期限',
    DateKind.expires => '有效期截止日期',
    DateKind.bestBefore => '保质期截止日期',
    DateKind.freezeBy => '冷冻期限',
    DateKind.sellBy => '销售期限',
    DateKind.displayUntil => '陈列期限',
  };

  /// "3月底" already says that the date runs to the end of the month.
  @override
  String printedMonthSource(DateKind kind, String month) =>
      printedInMonth(kind, month);

  @override
  String onceOpened(ShelfDuration duration) =>
      duration.isSameDay ? '开封当天' : '开封后${this.duration(duration)}';

  @override
  String keepsAfterOpening(ShelfDuration duration) => duration.isSameDay
      ? '开封当天用完'
      : '开封后可保存${this.duration(duration)}';

  @override
  String openedPlus(String date, ShelfDuration duration) =>
      '$date开封 + ${this.duration(duration)}';

  @override
  String fromPurchase(ShelfDuration duration) =>
      duration.isSameDay ? '购买当天' : '购买后${this.duration(duration)}';

  @override
  String boughtPlus(String? date, ShelfDuration duration) =>
      '${date == null ? '购买' : '$date购买'} + ${this.duration(duration)}';

  @override
  String get shelfLifeName => '保质期';

  @override
  String shelfLifeNeedsProductionDate(ShelfDuration duration) =>
      '保质期${this.duration(duration)}，请补充生产日期';

  @override
  String madeNeedsShelfLife(String date) => '$date生产，请补充保质期';

  @override
  String madePlus(String date, ShelfDuration duration) =>
      '$date生产 + ${this.duration(duration)}';

  @override
  String madeKeeps(String date, ShelfDuration duration) =>
      '$date生产，保质期${this.duration(duration)}';

  @override
  String keepsFromProduction(ShelfDuration duration) =>
      '自生产日起保质${this.duration(duration)}';

  @override
  String madeOn(String date) => '$date生产';

  @override
  String parseNote(ParseNote note) {
    final quoted = _quote(note.quote);
    switch (note.kind) {
      case ParseNoteKind.ambiguousDate:
        final date = note.date;
        final read = date == null ? '' : '识别为${unambiguousDate(date)}';
        return '已将$quoted$read。如有误，请在设置中更改日期顺序。';
      case ParseNoteKind.yearAssumed:
        return '$quoted没有年份，已按${note.date?.year}年计算。';
      case ParseNoteKind.headingMatched:
        return '已将${_quote(note.heading)}与$quoted对应。';
      case ParseNoteKind.productionDateTaken:
        return '已将$quoted作为生产日期。';
      case ParseNoteKind.shelfLifeWithoutProductionDate:
        final life = note.duration;
        final found = life == null ? '' : duration(life);
        return '找到保质期$found，但没有生产日期。请在下方补充。';
      case ParseNoteKind.productionDateWithoutShelfLife:
        return '找到生产日期，但没有保质期。请补充保质期。';
      case ParseNoteKind.assumedAfterOpening:
        return '假定$quoted从开封时算起。';
      case ParseNoteKind.readAsBestBefore:
        return '$quoted旁边没有说明文字，已按保质期截止日期处理。';
      case ParseNoteKind.ignoredProductionDate:
        return '已忽略$quoted，它看起来像生产日期。';
    }
  }

  @override
  String backupProblem(BackupProblem problem) => switch (problem) {
    BackupProblem.notJson => '此文件不是有效的 JSON。',
    BackupProblem.notShelfLife => '这不是 Shelf-life 备份。',
    BackupProblem.newerVersion => '此备份来自更新版本的 Shelf-life。',
  };

  // ---------------------------------------------------------------- general

  @override
  String get cancel => '取消';

  @override
  String get undo => '撤销';

  @override
  String get allow => '允许';

  @override
  String get more => '更多';

  @override
  String get remove => '移除';

  @override
  String get delete => '删除';

  @override
  String get discard => '放弃';

  @override
  String get clear => '清空';

  @override
  String get options => '选项';

  @override
  String get fewerDays => '减少天数';

  @override
  String get moreDays => '增加天数';

  @override
  String get tapToChange => '点按以修改';

  // ---------------------------------------------- badges and the date card

  @override
  String get badgeSealed => '未开封';

  @override
  String get badgeNoDate => '无日期';

  @override
  String badgeUnit(int days) {
    if (days < 0) return '过期';
    if (days == 0) return '今天';
    return '天';
  }

  @override
  String get badgeSealedSemantics => '开封后开始计时';

  @override
  String badgeSemantics(int days) {
    if (days < 0) return '已过期${-days}天';
    if (days == 0) return '今天是最后一天';
    return '还剩$days天';
  }

  @override
  String get noDateYet => '还没有日期';

  @override
  String goodUntil(String date) => '可用至$date';

  @override
  String expiredOn(String date) => '已于$date过期';

  @override
  String ownDateDetail(String relative) => '自定日期，$relative';

  @override
  String shopDateOnlyDetail(String relative) => '仅找到销售类日期，$relative';

  @override
  String lapsedDetail(String relative) => '$relative过期';

  @override
  String lastGoodDayDetail(String relative) => '最后一天：$relative';

  @override
  String get countsDownOnceOpened => '开封后开始计时';

  @override
  String get almostThere => '还差一步';

  @override
  String get addProductionDateToGetDate => '补充生产日期即可得到日期';

  @override
  String get addShelfLifeToGetDate => '补充保质期即可得到日期';

  @override
  String get scanOrTypeLabel => '扫描或输入标签，或在下方添加日期';

  // ------------------------------------------------------------- home page

  @override
  String get dailyDigest => '每日摘要';

  @override
  String get history => '历史记录';

  @override
  String get settings => '设置';

  @override
  String get addItem => '添加物品';

  @override
  String get scanALabel => '扫描标签';

  @override
  String get scanALabelSubtitle => '拍下包装上的日期';

  @override
  String get readASavedPhoto => '读取已保存的照片';

  @override
  String get typeItIn => '手动输入';

  @override
  String get sectionExpired => '已过期';

  @override
  String get sectionToday => '今天是最后一天';

  @override
  String get sectionTomorrow => '明天';

  @override
  String get sectionWithinAWeek => '一周内';

  @override
  String get sectionLater => '以后';

  @override
  String get sectionNeedsADate => '需要日期';

  @override
  String get notificationsOffNotice => '通知已关闭，每日摘要无法送达。';

  @override
  String recoveryNotice(String fileName) =>
      '无法读取已保存的库存，Shelf-life 已新建一份。旧文件已保留为 $fileName。';

  @override
  String get sealed => '未开封';

  @override
  String get yourOwnDate => '自定日期';

  @override
  String get tapToAddADate => '点按以添加日期';

  @override
  String get usedUp => '用完';

  @override
  String get thrownOut => '丢弃';

  @override
  String itemUsedUp(String name) => '$name已用完';

  @override
  String itemThrownOut(String name) => '$name已丢弃';

  @override
  String get openedToday => '今天开封';

  @override
  String itemMarkedOpened(String name) => '$name已标记为开封';

  @override
  String itemOpenedGoodUntil(String name, String date) =>
      '$name已开封，可用至$date。';

  @override
  String get digestOff => '每日摘要已关闭';

  @override
  String get digestOffHint => '在设置中开启后，每天会收到一条消息。';

  @override
  String get nothingToReport => '暂时没有需要提醒的';

  @override
  String nothingInHorizon(int days) => '未来$days天内没有物品到期。';

  @override
  String nextDigestToday(String clock) => '下次摘要：今天 $clock';

  @override
  String nextDigestTomorrow(String clock) => '下次摘要：明天 $clock';

  @override
  String nextDigestOn(CalendarDate day, CalendarDate today, String clock) =>
      '下次摘要：${dateWithWeekday(day, today: today)} $clock';

  @override
  String get emptyShelfTitle => '库存还是空的';

  @override
  String get emptyShelfBody =>
      '扫描标签或输入标签上的文字。Shelf-life 会把标签上的所有日期换算成一个最终到期日，'
      '并在物品过期前每天发送一条摘要。';

  @override
  String get typeItInInstead => '改为手动输入';

  // ----------------------------------------------------------- item editor

  @override
  String get noTextFound => '未识别到文字。请靠近日期重拍，或手动输入。';

  @override
  String get noDatesFound => '已读取标签，但没有找到日期。请检查下方文字。';

  @override
  String couldNotReadPhoto(String detail) => '无法读取照片：$detail';

  @override
  String get boughtOnHelp => '购买日期';

  @override
  String get openedOnHelp => '开封日期';

  @override
  String get goodUntilHelp => '可用至';

  @override
  String get giveItAName => '请输入名称';

  @override
  String couldNotSave(String error) => '无法保存：$error';

  @override
  String deleteItemTitle(String name) => '要删除${_quote(name)}吗？';

  @override
  String get deleteItemMessage => '将永久删除，不会进入历史记录。';

  @override
  String get discardChangesTitle => '放弃更改？';

  @override
  String get discardChangesMessage => '对此物品的修改将会丢失。';

  @override
  String get editItem => '编辑物品';

  @override
  String get markUsedUp => '标记为已用完';

  @override
  String get markThrownOut => '标记为已丢弃';

  @override
  String get nameLabel => '名称';

  @override
  String get nameHint => '希腊酸奶、防晒霜、酱油';

  @override
  String get labelHeading => '标签';

  @override
  String get labelFieldLabel => '标签上的文字';

  @override
  String get labelFieldHint =>
      '保质期至 2027年03月12日\n开封后请于5天内食用\n生产日期 2026-06-01 保质期 12个月';

  @override
  String get scanLabel => '扫描标签';

  @override
  String get fromPhoto => '从照片读取';

  @override
  String get addDateOrShelfLife => '添加日期或保质期';

  @override
  String get datesHeading => '日期';

  @override
  String get bought => '购买日期';

  @override
  String get opened => '已开封';

  @override
  String get stillSealed => '尚未开封';

  @override
  String openedTapToChange(String date) => '$date。点按日期可修改。';

  @override
  String get changeOpeningDate => '修改开封日期';

  @override
  String get reminderHeading => '提醒';

  @override
  String get useMyOwnDate => '使用自定日期';

  @override
  String myOwnDate(String date) => '自定日期：$date';

  @override
  String get ownDateSubtitle => '替代标签上的日期，例如冷冻之后';

  @override
  String get backToLabelDates => '恢复使用标签日期';

  @override
  String get notesLabel => '备注';

  @override
  String addedOn(String date) => '添加于$date';

  @override
  String get saveItem => '保存物品';

  @override
  String get saveChanges => '保存更改';

  @override
  String get tapToAddProductionDate => '点按以添加生产日期';

  @override
  String get tapToAddShelfLife => '点按以添加保质期';

  @override
  String fromTheLabel(String snippet) => '来自标签：${_quote(snippet)}';

  @override
  String get addedByYou => '手动添加';

  @override
  String leadDaysTitle(int days) =>
      days == 0 ? '仅在当天的摘要中' : '提前$days天出现在摘要中';

  @override
  String get appDefault => '应用默认';

  @override
  String get justForThisItem => '仅此物品';

  // ------------------------------------------------------------ rule sheet

  @override
  String get ruleTypePrinted => '印刷日期';

  @override
  String get ruleTypeOpening => '开封后';

  @override
  String get ruleTypeShelfLife => '保质期';

  @override
  String get ruleTypePurchase => '购买后';

  @override
  String get addARule => '添加规则';

  @override
  String get editRule => '编辑规则';

  @override
  String get anyDayInMonth => '该月任意一天';

  @override
  String get dateOnLabel => '标签上的日期';

  @override
  String get productionDateHelp => '生产日期';

  @override
  String get keepsOnceOpenedPrompt => '开封后可保存多久';

  @override
  String get keepsFromPurchasePrompt => '自购买之日起可保存多久';

  @override
  String get shelfLifePrompt => '保质期';

  @override
  String get chooseProductionDate => '选择生产日期';

  @override
  String get productionDateHint => '生产日期、MFG 或包装日期';

  @override
  String get addRule => '添加';

  @override
  String get updateRule => '更新';

  @override
  String get shopDatesNote => '销售类日期只在标签上没有其他日期时才会计入。';

  @override
  String get monthOnly => '仅月份';

  @override
  String get monthOnlySubtitle =>
      '适用于${_quote('EXP 03/2027')}这类日期，有效至当月月底';

  @override
  String get amount => '数量';

  // -------------------------------------------------------------- settings

  @override
  String get languageHeading => '语言';

  @override
  String get languageSystemDefault => '跟随系统';

  @override
  String languageSystemChoice(String nativeName) => '跟随系统（$nativeName）';

  @override
  String get languageNote => '无论在这里选择哪种语言，都能识别所有支持语言的标签。';

  @override
  String languageName(AppLanguage language) => switch (language) {
    AppLanguage.system => '跟随系统',
    AppLanguage.en => '英语',
    AppLanguage.fr => '法语',
    AppLanguage.zh => '简体中文',
    AppLanguage.ja => '日语',
  };

  @override
  String get sendDailyDigest => '发送每日摘要';

  @override
  String get sendDailyDigestSubtitle => '每天最多一条，且仅在有物品临近日期时发送';

  @override
  String get time => '时间';

  @override
  String get warnMe => '提前提醒';

  @override
  String warnMeSubtitle(int days) =>
      days == 0 ? '仅在最后一天' : '提前$days天，以及当天';

  @override
  String get notificationsBlocked => '通知已被阻止';

  @override
  String get notificationsBlockedSubtitle => '允许通知后才能收到摘要';

  @override
  String get sendTestDigest => '发送测试摘要';

  @override
  String get sendTestDigestSubtitle => '立即发送今天的摘要';

  @override
  String get testDigestSent => '测试摘要已发送';

  @override
  String get readingLabelsHeading => '标签识别';

  @override
  String get dateOrderExplainer => '如何解读 03/04/2027 这类纯数字日期，其中任一部分都可能是月份。';

  @override
  String get yourDataHeading => '你的数据';

  @override
  String get exportBackup => '导出备份';

  @override
  String get exportBackupSubtitle => '将所有物品和设置保存为一个文件';

  @override
  String get importBackup => '导入备份';

  @override
  String get importBackupSubtitle => '合并或恢复 Shelf-life 备份文件';

  @override
  String historyCount(int count) => '$count件已用完或丢弃';

  @override
  String get aboutHeading => '关于';

  @override
  String get staysOnPhone => '所有数据都只保存在这部手机上';

  @override
  String get staysOnPhoneBody => '无需账号，也不联网。标签在本机识别，备份只保存到你选择的位置。';

  @override
  String get aboutBody => '最终到期日取标签上所有规则中最早的日期：印刷的日期、开封后的期限，以及生产日期加保质期。';

  // ---------------------------------------------------------------- backup

  @override
  String get saveBackupDialogTitle => '保存 Shelf-life 备份';

  @override
  String get backupSaved => '备份已保存';

  @override
  String couldNotSaveBackup(String error) => '无法保存备份：$error';

  @override
  String get chooseBackupDialogTitle => '选择 Shelf-life 备份';

  @override
  String couldNotOpenFile(String error) => '无法打开文件：$error';

  @override
  String get importBackupTitle => '导入备份';

  @override
  String get importBackupExplainer =>
      '“合并”会把备份加入现有内容，两边都有的物品保留较新的版本。“替换”会用备份取代当前的库存和设置。';

  @override
  String get replace => '替换';

  @override
  String get merge => '合并';

  @override
  String restoredItems(int count) => '已从备份恢复$count件物品';

  @override
  String mergedItems(int added, int updated) => '新增$added件，更新$updated件';

  // ----------------------------------------------------------- digest page

  @override
  String digestExplainer(String time, int leadDays) {
    final window = leadDays == 0 ? '当天' : '$leadDays天内';
    return '在有物品$window到期、或前一天刚过期的日子，于 $time 发送一条消息。其他日子不打扰。';
  }

  @override
  String get digestTurnedOff => '摘要已关闭';

  @override
  String get turnItOnInSettings => '请在设置中开启。';

  @override
  String get nothingScheduled => '暂无计划';

  @override
  String get couldNotSchedule => '无法安排通知';

  @override
  String get todaysDigestSent => '已发送今天的摘要';

  @override
  String get sendNow => '立即发送';

  // --------------------------------------------------------------- history

  @override
  String get clearHistory => '清空历史记录';

  @override
  String get clearHistoryTitle => '清空历史记录？';

  @override
  String clearHistoryMessage(int count) => count == 1
      ? '这件已用完或已丢弃的物品将被永久删除。'
      : '全部$count件已用完和已丢弃的物品将被永久删除。';

  @override
  String get historyEmpty => '标记为已用完或已丢弃的物品会显示在这里。';

  @override
  String historySummary(int used, int thrownOut) =>
      '已用完$used件，已丢弃$thrownOut件';

  @override
  String historyLine({
    required bool used,
    required String date,
    required String spot,
  }) => '$date${used ? '用完' : '丢弃'} · $spot';

  @override
  String backOnShelf(String name) => '$name已放回库存';

  @override
  String get putBackOnShelf => '放回库存';

  @override
  String get deleteForGood => '永久删除';

  // ---------------------------------------------------- digest notification

  @override
  String expiresToday(String name) => '$name今天到期';

  @override
  String countExpireToday(int count) => '$count件物品今天到期';

  /// 将于 keeps a name that ends in a digit apart from a number of days.
  @override
  String expiresRelative(String name, String relative) =>
      '$name将于$relative到期';

  @override
  String countExpireSoon(int count) => '$count件物品即将到期';

  @override
  String expiredYesterday(String name) => '$name昨天已过期';

  @override
  String countExpiredYesterday(int count) => '$count件物品昨天已过期';

  @override
  String get summaryExpired => '已过期';

  @override
  String summaryGroup(String label, List<String> names) =>
      '$label：${names.join('、')}';

  @override
  String alreadyExpired(int count) => '另有$count件早已过期';

  @override
  String get lineExpiredYesterday => '昨天已过期';

  @override
  String moreAlreadyExpired(int count) => '另有$count件早已过期，请检查库存';

  @override
  String testDigestNothingTitle(int leadDays) =>
      leadDays == 0 ? '今天没有物品到期' : '未来$leadDays天内没有物品到期';

  @override
  String get testDigestNothingBody => '有物品临近到期时，Shelf-life 会通知你。';

  @override
  String get digestChannelDescription => '每天一条消息，列出即将到期的物品。';
}
