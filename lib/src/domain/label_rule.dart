import 'calendar_date.dart';

enum DurationUnit { day, week, month, year }

/// A length of time printed on a label, such as "3 days" or "12 months".
class ShelfDuration {
  const ShelfDuration(this.amount, this.unit);

  const ShelfDuration.days(this.amount) : unit = DurationUnit.day;

  const ShelfDuration.weeks(this.amount) : unit = DurationUnit.week;

  const ShelfDuration.months(this.amount) : unit = DurationUnit.month;

  const ShelfDuration.years(this.amount) : unit = DurationUnit.year;

  final int amount;
  final DurationUnit unit;

  CalendarDate addTo(CalendarDate date) => switch (unit) {
    DurationUnit.day => date.addDays(amount),
    DurationUnit.week => date.addDays(amount * 7),
    DurationUnit.month => date.addMonths(amount),
    DurationUnit.year => date.addYears(amount),
  };

  /// A rough length in days, for comparing durations of different units.
  int get approximateDays => switch (unit) {
    DurationUnit.day => amount,
    DurationUnit.week => amount * 7,
    DurationUnit.month => amount * 30,
    DurationUnit.year => amount * 365,
  };

  /// "3 days", "1 week", "12 months", or "same day" for zero days.
  String describe() {
    if (amount == 0 && unit == DurationUnit.day) return 'same day';
    final noun = switch (unit) {
      DurationUnit.day => 'day',
      DurationUnit.week => 'week',
      DurationUnit.month => 'month',
      DurationUnit.year => 'year',
    };
    return '$amount $noun${amount == 1 ? '' : 's'}';
  }

  Map<String, Object?> toJson() => {'amount': amount, 'unit': unit.name};

  static ShelfDuration? fromJson(Object? json) {
    if (json is! Map) return null;
    final amount = json['amount'];
    final unit = DurationUnit.values.asNameMap()[json['unit']];
    if (amount is! int || unit == null || amount < 0) return null;
    return ShelfDuration(amount, unit);
  }

  @override
  bool operator ==(Object other) =>
      other is ShelfDuration && other.amount == amount && other.unit == unit;

  @override
  int get hashCode => Object.hash(amount, unit);

  @override
  String toString() => describe();
}

/// The kinds of date printed on labels.
enum DateKind {
  useBy('Use by'),
  expires('Expires'),
  bestBefore('Best before'),
  freezeBy('Freeze by'),
  sellBy('Sell by'),
  displayUntil('Display until');

  const DateKind(this.label);

  final String label;

  /// Retail dates tell the shop when to take the item off the shelf, not the
  /// buyer when to stop using it. They only count when nothing else does.
  bool get isAdvisory => this == sellBy || this == displayUntil;
}

enum DatePrecision { day, month }

/// Whether a rule was read from the label text or added by hand.
enum RuleSource { label, manual }

/// One statement on a label that limits how long an item keeps.
sealed class LabelRule {
  const LabelRule({required this.source, this.snippet});

  final RuleSource source;

  /// The label text the rule was read from, if any.
  final String? snippet;

  LabelRule withSource(RuleSource source);

  Map<String, Object?> toJson();

  Map<String, Object?> _baseJson(String type) => {
    'type': type,
    'source': source.name,
    if (snippet != null) 'snippet': snippet,
  };

  static LabelRule? fromJson(Object? json) {
    if (json is! Map) return null;
    final source =
        RuleSource.values.asNameMap()[json['source']] ?? RuleSource.manual;
    final snippet = json['snippet'] is String ? json['snippet'] as String : null;
    switch (json['type']) {
      case 'printed':
        final kind = DateKind.values.asNameMap()[json['kind']];
        final date = CalendarDate.tryParse(json['date']);
        if (kind == null || date == null) return null;
        return PrintedDateRule(
          kind: kind,
          date: date,
          precision:
              DatePrecision.values.asNameMap()[json['precision']] ??
              DatePrecision.day,
          source: source,
          snippet: snippet,
        );
      case 'afterOpening':
        final duration = ShelfDuration.fromJson(json['duration']);
        if (duration == null) return null;
        return AfterOpeningRule(
          duration: duration,
          source: source,
          snippet: snippet,
        );
      case 'afterPurchase':
        final duration = ShelfDuration.fromJson(json['duration']);
        if (duration == null) return null;
        return AfterPurchaseRule(
          duration: duration,
          source: source,
          snippet: snippet,
        );
      case 'shelfLife':
        return ShelfLifeRule(
          producedOn: CalendarDate.tryParse(json['producedOn']),
          duration: ShelfDuration.fromJson(json['duration']),
          source: source,
          snippet: snippet,
        );
    }
    return null;
  }
}

/// A date printed on the label: "Use by 28 DEC 2026", "EXP 03/2027".
class PrintedDateRule extends LabelRule {
  const PrintedDateRule({
    required this.kind,
    required this.date,
    this.precision = DatePrecision.day,
    super.source = RuleSource.manual,
    super.snippet,
  });

  final DateKind kind;

  /// For month precision this is the first day of the month.
  final CalendarDate date;
  final DatePrecision precision;

  /// The last day the date covers. A month-only date such as "EXP 03/2027"
  /// runs to the end of that month.
  CalendarDate get lastDay =>
      precision == DatePrecision.month ? date.endOfMonth : date;

  @override
  PrintedDateRule withSource(RuleSource source) => PrintedDateRule(
    kind: kind,
    date: date,
    precision: precision,
    source: source,
    snippet: snippet,
  );

  @override
  Map<String, Object?> toJson() => {
    ..._baseJson('printed'),
    'kind': kind.name,
    'date': date.toIso(),
    'precision': precision.name,
  };

  @override
  bool operator ==(Object other) =>
      other is PrintedDateRule &&
      other.kind == kind &&
      other.date == date &&
      other.precision == precision;

  @override
  int get hashCode => Object.hash('printed', kind, date, precision);

  @override
  String toString() =>
      'PrintedDateRule(${kind.name}, $date${precision == DatePrecision.month ? ' month' : ''})';
}

/// "Once opened, use within 3 days", or a 12M period-after-opening symbol.
class AfterOpeningRule extends LabelRule {
  const AfterOpeningRule({
    required this.duration,
    super.source = RuleSource.manual,
    super.snippet,
  });

  final ShelfDuration duration;

  @override
  AfterOpeningRule withSource(RuleSource source) =>
      AfterOpeningRule(duration: duration, source: source, snippet: snippet);

  @override
  Map<String, Object?> toJson() => {
    ..._baseJson('afterOpening'),
    'duration': duration.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is AfterOpeningRule && other.duration == duration;

  @override
  int get hashCode => Object.hash('afterOpening', duration);

  @override
  String toString() => 'AfterOpeningRule($duration)';
}

/// "Use within 5 days of purchase", or a keep time for unlabelled produce.
class AfterPurchaseRule extends LabelRule {
  const AfterPurchaseRule({
    required this.duration,
    super.source = RuleSource.manual,
    super.snippet,
  });

  final ShelfDuration duration;

  @override
  AfterPurchaseRule withSource(RuleSource source) =>
      AfterPurchaseRule(duration: duration, source: source, snippet: snippet);

  @override
  Map<String, Object?> toJson() => {
    ..._baseJson('afterPurchase'),
    'duration': duration.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is AfterPurchaseRule && other.duration == duration;

  @override
  int get hashCode => Object.hash('afterPurchase', duration);

  @override
  String toString() => 'AfterPurchaseRule($duration)';
}

/// A production date plus a shelf life, as on most Chinese labels:
/// "生产日期 2026-06-01, 保质期 12个月". Either half may still be missing
/// when the label says "see package" for the date.
class ShelfLifeRule extends LabelRule {
  const ShelfLifeRule({
    this.producedOn,
    this.duration,
    super.source = RuleSource.manual,
    super.snippet,
  });

  final CalendarDate? producedOn;
  final ShelfDuration? duration;

  bool get isComplete => producedOn != null && duration != null;

  ShelfLifeRule copyWith({
    CalendarDate? producedOn,
    ShelfDuration? duration,
    RuleSource? source,
  }) => ShelfLifeRule(
    producedOn: producedOn ?? this.producedOn,
    duration: duration ?? this.duration,
    source: source ?? this.source,
    snippet: snippet,
  );

  @override
  ShelfLifeRule withSource(RuleSource source) => ShelfLifeRule(
    producedOn: producedOn,
    duration: duration,
    source: source,
    snippet: snippet,
  );

  @override
  Map<String, Object?> toJson() => {
    ..._baseJson('shelfLife'),
    if (producedOn != null) 'producedOn': producedOn!.toIso(),
    if (duration != null) 'duration': duration!.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is ShelfLifeRule &&
      other.producedOn == producedOn &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash('shelfLife', producedOn, duration);

  @override
  String toString() => 'ShelfLifeRule($producedOn + $duration)';
}
