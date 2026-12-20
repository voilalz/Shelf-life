/// How to read an all-number date such as 03/04/2027, where either part
/// could be the month.
enum DateOrder {
  dayFirst('Day first', '31/12/2026'),
  monthFirst('Month first', '12/31/2026'),
  yearFirst('Year first', '2026/12/31');

  const DateOrder(this.label, this.example);

  final String label;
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

class AppSettings {
  const AppSettings({
    this.digestEnabled = true,
    this.digestHour = 8,
    this.digestMinute = 0,
    this.leadDays = 2,
    this.dateOrder = DateOrder.dayFirst,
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

  final DateOrder dateOrder;

  AppSettings copyWith({
    bool? digestEnabled,
    int? digestHour,
    int? digestMinute,
    int? leadDays,
    DateOrder? dateOrder,
  }) => AppSettings(
    digestEnabled: digestEnabled ?? this.digestEnabled,
    digestHour: digestHour ?? this.digestHour,
    digestMinute: digestMinute ?? this.digestMinute,
    leadDays: leadDays ?? this.leadDays,
    dateOrder: dateOrder ?? this.dateOrder,
  );

  Map<String, Object?> toJson() => {
    'digestEnabled': digestEnabled,
    'digestHour': digestHour,
    'digestMinute': digestMinute,
    'leadDays': leadDays,
    'dateOrder': dateOrder.name,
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
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.digestEnabled == digestEnabled &&
      other.digestHour == digestHour &&
      other.digestMinute == digestMinute &&
      other.leadDays == leadDays &&
      other.dateOrder == dateOrder;

  @override
  int get hashCode =>
      Object.hash(digestEnabled, digestHour, digestMinute, leadDays, dateOrder);
}
