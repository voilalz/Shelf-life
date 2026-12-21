import 'package:material_ui/material_ui.dart';

import '../domain/calendar_date.dart';
import '../domain/effective_date.dart';
import '../domain/item.dart';
import '../domain/label_rule.dart';
import '../l10n/localizations.dart';
import 'theme.dart';

IconData ruleIcon(LabelRule rule) => switch (rule) {
  PrintedDateRule() => Icons.event_outlined,
  AfterOpeningRule() => Icons.lock_open_outlined,
  AfterPurchaseRule() => Icons.shopping_bag_outlined,
  ShelfLifeRule() => Icons.factory_outlined,
};

/// The coloured square at the start of each item row: days left, or an
/// icon when the item has no date yet.
class DaysBadge extends StatelessWidget {
  const DaysBadge({super.key, required this.urgency, this.daysLeft});

  final Urgency urgency;
  final int? daysLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    final (background, foreground) = urgencyColors(urgency, theme.colorScheme);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(color: foreground);
    final days = daysLeft;
    final Widget content;
    final String semantics;
    if (days == null) {
      final waiting = urgency == Urgency.waiting;
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            waiting ? Icons.hourglass_empty : Icons.help_outline,
            size: 20,
            color: foreground,
          ),
          _BadgeLabel(waiting ? s.badgeSealed : s.badgeNoDate, labelStyle),
        ],
      );
      semantics = waiting ? s.badgeSealedSemantics : s.noDateYet;
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            days < 0 ? '${-days}' : '$days',
            style: theme.textTheme.titleMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          _BadgeLabel(s.badgeUnit(days), labelStyle),
        ],
      );
      semantics = s.badgeSemantics(days);
    }
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: content,
      ),
    );
  }
}

/// The word under a badge's number or icon. Words differ in length from
/// language to language, so a long one shrinks to fit the badge instead of
/// overflowing it.
class _BadgeLabel extends StatelessWidget {
  const _BadgeLabel(this.text, this.style);

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1, style: style),
      ),
    );
  }
}

/// The headline of the item editor: the one date that counts, and how
/// every rule on the label adds up to it.
class EffectiveDateCard extends StatelessWidget {
  const EffectiveDateCard({
    super.key,
    required this.item,
    required this.effective,
    required this.today,
    required this.leadDays,
  });

  final ShelfItem item;
  final EffectiveDate effective;
  final CalendarDate today;
  final int leadDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    final date = effective.date;
    final urgency = UrgencyRules.classify(effective, today, leadDays);
    final (background, foreground) = urgencyColors(urgency, theme.colorScheme);
    final String headline;
    final String detail;
    if (date != null) {
      final days = today.daysUntil(date);
      final when = s.dateWithWeekday(date, today: today);
      headline = days < 0 ? s.expiredOn(when) : s.goodUntil(when);
      final relative = s.relative(date, today);
      detail = effective.isOverride
          ? s.ownDateDetail(relative)
          : effective.advisoryOnly
          ? s.shopDateOnlyDetail(relative)
          : days < 0
          ? s.lapsedDetail(relative)
          : s.lastGoodDayDetail(relative);
    } else if (effective.waitingForOpening.isNotEmpty) {
      final rule = effective.waitingForOpening.first.rule as AfterOpeningRule;
      headline = s.countsDownOnceOpened;
      detail = s.keepsAfterOpening(rule.duration);
    } else if (effective.incomplete.isNotEmpty) {
      headline = s.almostThere;
      detail = effective.incomplete.first.state == OutcomeState.needsProductionDate
          ? s.addProductionDateToGetDate
          : s.addShelfLifeToGetDate;
    } else {
      headline = s.noDateYet;
      detail = s.scanOrTypeLabel;
    }

    return Card.filled(
      color: background,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              headline,
              style: theme.textTheme.titleLarge?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
            ),
            if (effective.outcomes.isNotEmpty && !effective.isOverride) ...[
              const SizedBox(height: 12),
              for (final outcome in effective.outcomes)
                _OutcomeLine(
                  outcome: outcome,
                  item: item,
                  today: today,
                  deciding: identical(outcome, effective.deciding),
                  color: foreground,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OutcomeLine extends StatelessWidget {
  const _OutcomeLine({
    required this.outcome,
    required this.item,
    required this.today,
    required this.deciding,
    required this.color,
  });

  final RuleOutcome outcome;
  final ShelfItem item;
  final CalendarDate today;
  final bool deciding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    final date = outcome.date;
    final explanation = s.ruleSource(
      outcome.rule,
      today: today,
      openedOn: item.openedOn,
      purchasedOn: item.purchasedOn,
    );
    final text = date == null
        ? explanation
        : '$explanation → ${s.shortDate(date, today: today)}';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              deciding
                  ? Icons.check_circle
                  : date == null
                  ? Icons.schedule
                  : Icons.radio_button_unchecked,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: deciding ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A heading above a group of rows.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

Future<CalendarDate?> pickCalendarDate(
  BuildContext context, {
  required CalendarDate initial,
  required CalendarDate today,
  String? helpText,
}) async {
  final first = DateTime(today.year - 10);
  final last = DateTime(today.year + 15, 12, 31);
  var initialDate = initial.toDateTime();
  if (initialDate.isBefore(first)) initialDate = first;
  if (initialDate.isAfter(last)) initialDate = last;
  final picked = await showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: first,
    lastDate: last,
    helpText: helpText,
  );
  return picked == null ? null : CalendarDate.fromDateTime(picked);
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.strings.cancel),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
