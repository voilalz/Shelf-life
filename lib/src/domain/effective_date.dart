import 'calendar_date.dart';
import 'date_text.dart';
import 'item.dart';
import 'label_rule.dart';

/// Why a rule did or did not produce a date.
enum OutcomeState {
  /// The rule gives a last good day.
  dated,

  /// "Use within N days of opening", and the item is still sealed.
  waitingForOpening,

  /// A shelf life with no production date yet.
  needsProductionDate,

  /// A production date with no shelf life yet.
  needsShelfLife,
}

/// One rule evaluated against one item.
class RuleOutcome {
  const RuleOutcome({required this.rule, required this.state, this.date});

  final LabelRule rule;
  final OutcomeState state;

  /// The last good day, when [state] is [OutcomeState.dated].
  final CalendarDate? date;

  bool get isDated => date != null;

  /// A short line saying where the date comes from, such as
  /// "Opened Dec 20 + 3 days" or "Best before date".
  String explain({CalendarDate? today, CalendarDate? openedOn, CalendarDate? purchasedOn}) {
    switch (rule) {
      case final PrintedDateRule rule:
        if (rule.precision == DatePrecision.month) {
          return '${rule.kind.label} ${DateText.monthYear(rule.date)} (end of month)';
        }
        return '${rule.kind.label} date';
      case final AfterOpeningRule rule:
        if (openedOn == null) {
          return '${rule.duration.describe()} once opened';
        }
        return 'Opened ${DateText.short(openedOn, today: today)} + ${rule.duration.describe()}';
      case final AfterPurchaseRule rule:
        final start = purchasedOn == null
            ? 'Bought'
            : 'Bought ${DateText.short(purchasedOn, today: today)}';
        return '$start + ${rule.duration.describe()}';
      case final ShelfLifeRule rule:
        final produced = rule.producedOn;
        final duration = rule.duration;
        if (produced == null && duration == null) return 'Shelf life';
        if (produced == null) {
          return 'Shelf life ${duration!.describe()} - add the production date';
        }
        if (duration == null) {
          return 'Made ${DateText.short(produced, today: today)} - add the shelf life';
        }
        return 'Made ${DateText.short(produced, today: today)} + ${duration.describe()}';
    }
  }
}

/// The single date that matters for an item, and how it was reached.
class EffectiveDate {
  const EffectiveDate({
    required this.outcomes,
    this.date,
    this.deciding,
    this.isOverride = false,
    this.advisoryOnly = false,
  });

  /// The last good day, or null when no rule gives a date yet.
  final CalendarDate? date;

  /// The rule that set [date]. Null for an override or when undated.
  final RuleOutcome? deciding;

  /// Every rule on the item, evaluated.
  final List<RuleOutcome> outcomes;

  /// The user typed this date in, replacing the rules.
  final bool isOverride;

  /// Only sell-by or display-until dates were available.
  final bool advisoryOnly;

  bool get hasDate => date != null;

  /// Rules that will give a date once the item is opened.
  Iterable<RuleOutcome> get waitingForOpening =>
      outcomes.where((o) => o.state == OutcomeState.waitingForOpening);

  /// Rules that need more information from the user.
  Iterable<RuleOutcome> get incomplete => outcomes.where(
    (o) =>
        o.state == OutcomeState.needsProductionDate ||
        o.state == OutcomeState.needsShelfLife,
  );
}

/// Turns every rule on an item into one effective expiry date: the earliest
/// last good day of all the rules that apply.
abstract final class ExpiryEngine {
  static EffectiveDate evaluate(ShelfItem item) {
    final outcomes = [for (final rule in item.rules) evaluateRule(rule, item)];
    final override = item.overrideDate;
    if (override != null) {
      return EffectiveDate(date: override, outcomes: outcomes, isOverride: true);
    }
    final dated = outcomes.where((o) => o.isDated).toList();
    final binding = dated.where((o) => !_isAdvisory(o.rule)).toList();
    final pool = binding.isNotEmpty ? binding : dated;
    if (pool.isEmpty) return EffectiveDate(outcomes: outcomes);
    var best = pool.first;
    for (final outcome in pool.skip(1)) {
      final order = outcome.date!.compareTo(best.date!);
      if (order < 0 || (order == 0 && _rank(outcome.rule) < _rank(best.rule))) {
        best = outcome;
      }
    }
    return EffectiveDate(
      date: best.date,
      deciding: best,
      outcomes: outcomes,
      advisoryOnly: binding.isEmpty,
    );
  }

  static RuleOutcome evaluateRule(LabelRule rule, ShelfItem item) {
    switch (rule) {
      case final PrintedDateRule printed:
        return RuleOutcome(
          rule: rule,
          state: OutcomeState.dated,
          date: printed.lastDay,
        );
      case final AfterOpeningRule afterOpening:
        final opened = item.openedOn;
        if (opened == null) {
          return RuleOutcome(rule: rule, state: OutcomeState.waitingForOpening);
        }
        return RuleOutcome(
          rule: rule,
          state: OutcomeState.dated,
          date: afterOpening.duration.addTo(opened),
        );
      case final AfterPurchaseRule afterPurchase:
        return RuleOutcome(
          rule: rule,
          state: OutcomeState.dated,
          date: afterPurchase.duration.addTo(item.purchasedOn),
        );
      case final ShelfLifeRule shelfLife:
        final produced = shelfLife.producedOn;
        final duration = shelfLife.duration;
        if (produced == null) {
          return RuleOutcome(
            rule: rule,
            state: OutcomeState.needsProductionDate,
          );
        }
        if (duration == null) {
          return RuleOutcome(rule: rule, state: OutcomeState.needsShelfLife);
        }
        // The production day is day one of the shelf life, so 12 months from
        // 1 June runs to 31 May, matching how "保质期至" dates are printed.
        return RuleOutcome(
          rule: rule,
          state: OutcomeState.dated,
          date: CalendarDate.max(produced, duration.addTo(produced).addDays(-1)),
        );
    }
  }

  static bool _isAdvisory(LabelRule rule) =>
      rule is PrintedDateRule && rule.kind.isAdvisory;

  /// When two rules give the same day, the more binding one is shown as the
  /// reason.
  static int _rank(LabelRule rule) => switch (rule) {
    PrintedDateRule(kind: DateKind.useBy) => 0,
    PrintedDateRule(kind: DateKind.expires) => 1,
    AfterOpeningRule() => 2,
    ShelfLifeRule() => 3,
    PrintedDateRule(kind: DateKind.freezeBy) => 4,
    PrintedDateRule(kind: DateKind.bestBefore) => 5,
    AfterPurchaseRule() => 6,
    PrintedDateRule() => 7,
  };
}

/// How close an item is to its effective date.
enum Urgency { expired, today, soon, later, waiting, undated }

abstract final class UrgencyRules {
  /// [leadDays] is how early the item starts to count as [Urgency.soon].
  static Urgency classify(EffectiveDate effective, CalendarDate today, int leadDays) {
    final date = effective.date;
    if (date == null) {
      return effective.waitingForOpening.isNotEmpty
          ? Urgency.waiting
          : Urgency.undated;
    }
    final days = today.daysUntil(date);
    if (days < 0) return Urgency.expired;
    if (days == 0) return Urgency.today;
    if (days <= leadDays) return Urgency.soon;
    return Urgency.later;
  }
}
