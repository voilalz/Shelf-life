import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/calendar_date.dart';
import '../domain/date_text.dart';
import '../domain/label_rule.dart';
import 'widgets.dart';

/// Opens a sheet for adding a rule by hand, or editing [initial].
Future<LabelRule?> showRuleSheet(
  BuildContext context, {
  required CalendarDate today,
  LabelRule? initial,
}) {
  return showModalBottomSheet<LabelRule>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _RuleSheet(today: today, initial: initial),
  );
}

enum _RuleType {
  printed('Printed date', Icons.event_outlined),
  opening('Once opened', Icons.lock_open_outlined),
  shelfLife('Shelf life', Icons.factory_outlined),
  purchase('From purchase', Icons.shopping_bag_outlined);

  const _RuleType(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _RuleSheet extends StatefulWidget {
  const _RuleSheet({required this.today, this.initial});

  final CalendarDate today;
  final LabelRule? initial;

  @override
  State<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<_RuleSheet> {
  _RuleType _type = _RuleType.printed;
  DateKind _kind = DateKind.bestBefore;
  late CalendarDate _date;
  bool _monthOnly = false;
  CalendarDate? _producedOn;
  DurationUnit _unit = DurationUnit.day;
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    _date = widget.today.addDays(7);
    var amount = 3;
    switch (widget.initial) {
      case final PrintedDateRule rule:
        _type = _RuleType.printed;
        _kind = rule.kind;
        _date = rule.date;
        _monthOnly = rule.precision == DatePrecision.month;
      case final AfterOpeningRule rule:
        _type = _RuleType.opening;
        amount = rule.duration.amount;
        _unit = rule.duration.unit;
      case final AfterPurchaseRule rule:
        _type = _RuleType.purchase;
        amount = rule.duration.amount;
        _unit = rule.duration.unit;
      case final ShelfLifeRule rule:
        _type = _RuleType.shelfLife;
        _producedOn = rule.producedOn;
        if (rule.duration != null) {
          amount = rule.duration!.amount;
          _unit = rule.duration!.unit;
        } else {
          amount = 12;
          _unit = DurationUnit.month;
        }
      case null:
        break;
    }
    _amount = TextEditingController(text: '$amount');
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  ShelfDuration? get _duration {
    final amount = int.tryParse(_amount.text.trim());
    if (amount == null || amount < 0 || amount > 1500) return null;
    return ShelfDuration(amount, _unit);
  }

  LabelRule? get _result {
    switch (_type) {
      case _RuleType.printed:
        return PrintedDateRule(
          kind: _kind,
          date: _monthOnly ? _date.startOfMonth : _date,
          precision: _monthOnly ? DatePrecision.month : DatePrecision.day,
        );
      case _RuleType.opening:
        final duration = _duration;
        return duration == null ? null : AfterOpeningRule(duration: duration);
      case _RuleType.purchase:
        final duration = _duration;
        return duration == null ? null : AfterPurchaseRule(duration: duration);
      case _RuleType.shelfLife:
        final duration = _duration;
        final produced = _producedOn;
        if (duration == null || produced == null) return null;
        return ShelfLifeRule(producedOn: produced, duration: duration);
    }
  }

  Future<void> _pickDate() async {
    final picked = await pickCalendarDate(
      context,
      initial: _date,
      today: widget.today,
      helpText: _monthOnly ? 'Any day in the month' : 'Date on the label',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickProduced() async {
    final picked = await pickCalendarDate(
      context,
      initial: _producedOn ?? widget.today,
      today: widget.today,
      helpText: 'Production date',
    );
    if (picked != null) setState(() => _producedOn = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.initial == null ? 'Add a rule' : 'Edit rule',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final type in _RuleType.values)
                  ChoiceChip(
                    avatar: Icon(type.icon, size: 18),
                    label: Text(type.label),
                    selected: _type == type,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ...switch (_type) {
              _RuleType.printed => _printedFields(theme),
              _RuleType.opening => _durationFields(
                'How long it keeps once opened',
              ),
              _RuleType.purchase => _durationFields(
                'How long it keeps from the day you bought it',
              ),
              _RuleType.shelfLife => [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.factory_outlined),
                  title: Text(
                    _producedOn == null
                        ? 'Choose the production date'
                        : 'Made ${DateText.withWeekday(_producedOn!, today: widget.today)}',
                  ),
                  subtitle: const Text('生产日期, MFG or "packed on"'),
                  onTap: _pickProduced,
                ),
                ..._durationFields('Shelf life (保质期)'),
              ],
            },
            const SizedBox(height: 8),
            if (result != null)
              Text(
                ruleTitle(result, widget.today),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: result == null
                  ? null
                  : () => Navigator.of(context).pop(result),
              child: Text(widget.initial == null ? 'Add rule' : 'Update rule'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _printedFields(ThemeData theme) {
    const kinds = [
      DateKind.useBy,
      DateKind.bestBefore,
      DateKind.expires,
      DateKind.freezeBy,
      DateKind.sellBy,
      DateKind.displayUntil,
    ];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final kind in kinds)
            ChoiceChip(
              label: Text(kind.label),
              selected: _kind == kind,
              onSelected: (_) => setState(() => _kind = kind),
            ),
        ],
      ),
      if (_kind.isAdvisory)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Shop dates only count when the label has no other date.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_outlined),
        title: Text(
          _monthOnly
              ? DateText.monthYear(_date)
              : DateText.withWeekday(_date, today: widget.today),
        ),
        subtitle: const Text('Tap to change'),
        onTap: _pickDate,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Month only'),
        subtitle: const Text(
          'For dates like "EXP 03/2027", which run to the end of the month',
        ),
        value: _monthOnly,
        onChanged: (value) => setState(() => _monthOnly = value),
      ),
    ];
  }

  List<Widget> _durationFields(String label) {
    return [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(labelText: 'Amount'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final unit in DurationUnit.values)
                  ChoiceChip(
                    label: Text(switch (unit) {
                      DurationUnit.day => 'days',
                      DurationUnit.week => 'weeks',
                      DurationUnit.month => 'months',
                      DurationUnit.year => 'years',
                    }),
                    selected: _unit == unit,
                    onSelected: (_) => setState(() => _unit = unit),
                  ),
              ],
            ),
          ),
        ],
      ),
    ];
  }
}
