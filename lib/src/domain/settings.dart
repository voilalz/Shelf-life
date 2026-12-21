/// How to read an all-number date such as 03/04/2027, where either part
/// could be the month.
enum DateOrder {
  dayFirst('31/12/2026'),
  monthFirst('12/31/2026'),
  yearFirst('2026/12/31');

  const DateOrder(this.example);

  /// 31 December 2026 written in this order.
  final String example;

  /// A sensible default for a locale: month first in the US and a few
  /// neighbours, year first in East Asia, day first elsewhere.
  static DateOrder forLocale(String languageCode, String? countryCode) {
    const monthFirstCountries = {'US', 'PH', 'FM', 'MH', 'PW', 'BZ'};
    const yearFirstLanguages = {'zh', 'ja', 'ko', 'hu', 'lt', 'mn'};
    if (countryCode != null &&
        monthFirstCountries.contains(countryCode.toUpperCase())) {
      return DateOrder.monthFirst;
    }
    if (yearFirstLanguages.contains(languageCode.toLowerCase())) {
      return DateOrder.yearFirst;
    }
    return DateOrder.dayFirst;
  }
}

/// The languages the app can be shown in.
enum AppLanguage {
  /// The phone's language when the app has it, English otherwise.
  system('', ''),
  en('en', 'English'),
  fr('fr', 'Français'),
  zh('zh', '简体中文'),
  ja('ja', '日本語');

  const AppLanguage(this.code, this.nativeName);

  /// The ISO 639-1 code. Empty for [system].
  final String code;

  /// The language's name in itself, so that anyone can find theirs in the
  /// list whatever the app is showing. Empty for [system].
  final String nativeName;

  /// Every language the app is translated into, in the order offered.
  static const List<AppLanguage> translations = [en, fr, zh, ja];

  /// The translation for a language code such as 'fr', or null if the app
  /// has none.
  static AppLanguage? fromCode(String code) {
    final lower = code.toLowerCase();
    for (final language in translations) {
      if (language.code == lower) return language;
    }
    return null;
  }
}

class AppSettings {
  const AppSettings({
    this.digestEnabled = true,
    this.digestHour = 8,
    this.digestMinute = 0,
    this.leadDays = 2,
    this.dateOrder = DateOrder.dayFirst,
    this.language = AppLanguage.system,
  });

  static const int maxLeadDays = 30;

  /// Whether to send the daily digest at all.
  final bool digestEnabled;

  /// Local time of day the digest is sent.
  final int digestHour;
  final int digestMinute;

  /// How many days before an item's effective date it first appears in the
  /// digest. Items also appear on the day itself.
  final int leadDays;

  /// How all-number dates on labels are read. This follows the phone's
  /// region on first run, not [language]: the order depends on where the
  /// labels were printed, not on the language the app is read in.
  final DateOrder dateOrder;

  /// The language the app is shown in. Labels are read in every supported
  /// language whatever this is.
  final AppLanguage language;

  AppSettings copyWith({
    bool? digestEnabled,
    int? digestHour,
    int? digestMinute,
    int? leadDays,
    DateOrder? dateOrder,
    AppLanguage? language,
  }) => AppSettings(
    digestEnabled: digestEnabled ?? this.digestEnabled,
    digestHour: digestHour ?? this.digestHour,
    digestMinute: digestMinute ?? this.digestMinute,
    leadDays: leadDays ?? this.leadDays,
    dateOrder: dateOrder ?? this.dateOrder,
    language: language ?? this.language,
  );

  Map<String, Object?> toJson() => {
    'digestEnabled': digestEnabled,
    'digestHour': digestHour,
    'digestMinute': digestMinute,
    'leadDays': leadDays,
    'dateOrder': dateOrder.name,
    'language': language.name,
  };

  static AppSettings fromJson(Object? json) {
    const defaults = AppSettings();
    if (json is! Map) return defaults;
    int clampInt(Object? value, int min, int max, int fallback) =>
        value is int && value >= min && value <= max ? value : fallback;
    return AppSettings(
      digestEnabled: json['digestEnabled'] is bool
          ? json['digestEnabled'] as bool
          : defaults.digestEnabled,
      digestHour: clampInt(json['digestHour'], 0, 23, defaults.digestHour),
      digestMinute: clampInt(
        json['digestMinute'],
        0,
        59,
        defaults.digestMinute,
      ),
      leadDays: clampInt(json['leadDays'], 0, maxLeadDays, defaults.leadDays),
      dateOrder:
          DateOrder.values.asNameMap()[json['dateOrder']] ?? defaults.dateOrder,
      // Files from before languages existed have no entry and follow the
      // phone.
      language:
          AppLanguage.values.asNameMap()[json['language']] ?? defaults.language,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.digestEnabled == digestEnabled &&
      other.digestHour == digestHour &&
      other.digestMinute == digestMinute &&
      other.leadDays == leadDays &&
      other.dateOrder == dateOrder &&
      other.language == language;

  @override
  int get hashCode => Object.hash(
    digestEnabled,
    digestHour,
    digestMinute,
    leadDays,
    dateOrder,
    language,
  );
}
