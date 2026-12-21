import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/effective_date.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';
import '../l10n/localizations.dart';
import '../services/ocr_service.dart';
import '../state/shelf_controller.dart';
import 'home_page.dart' show SpotChips;
import 'rule_sheet.dart';
import 'widgets.dart';

enum _EditorAction { used, discarded, delete }

/// Adds a new item, or edits the one with [itemId].
class ItemEditorPage extends StatefulWidget {
  const ItemEditorPage({super.key, this.itemId, this.initialScan});

  final String? itemId;

  /// Starts by scanning a label from this source.
  final ScanSource? initialScan;

  @override
  State<ItemEditorPage> createState() => _ItemEditorPageState();
}

class _ItemEditorPageState extends State<ItemEditorPage> {
  late final ShelfController _controller;
  late final LabelScanner _scanner;
  late final ShelfItem _original;
  late final bool _isNew;
  late final TextEditingController _name;
  late final TextEditingController _label;
  late final TextEditingController _notes;

  late StorageSpot _spot;
  late CalendarDate _purchasedOn;
  CalendarDate? _openedOn;
  CalendarDate? _overrideDate;
  int? _leadDays;
  List<LabelRule> _labelRules = [];
  List<LabelRule> _manualRules = [];
  List<ParseNote> _parseNotes = [];

  /// Label rules the user removed or replaced, kept out of later parses.
  final Set<LabelRule> _suppressed = {};

  Timer? _parseTimer;
  bool _scanning = false;
  bool _saving = false;
  bool _dirty = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final scope = AppScope.read(context);
    _controller = scope.controller;
    _scanner = scope.scanner;
    final id = widget.itemId;
    final existing = id == null ? null : _controller.itemById(id);
    _isNew = existing == null;
    _original = existing ?? ShelfItem.create(name: '', now: _controller.now());
    _name = TextEditingController(text: _original.name);
    _label = TextEditingController(text: _original.labelText);
    _notes = TextEditingController(text: _original.notes);
    _spot = _original.spot;
    _purchasedOn = _original.purchasedOn;
    _openedOn = _original.openedOn;
    _overrideDate = _original.overrideDate;
    _leadDays = _original.leadDays;
    _labelRules = [
      for (final rule in _original.rules)
        if (rule.source == RuleSource.label) rule,
    ];
    _manualRules = [
      for (final rule in _original.rules)
        if (rule.source == RuleSource.manual) rule,
    ];
    final scan = widget.initialScan;
    if (scan != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(scan);
      });
    }
  }

  @override
  void dispose() {
    _parseTimer?.cancel();
    _name.dispose();
    _label.dispose();
    _notes.dispose();
    super.dispose();
  }

  ShelfItem get _draft => _original.copyWith(
    name: _name.text.trim(),
    spot: _spot,
    labelText: _label.text.trim(),
    rules: [..._labelRules, ..._manualRules],
    purchasedOn: _purchasedOn,
    openedOn: _openedOn,
    overrideDate: _overrideDate,
    leadDays: _leadDays,
    notes: _notes.text.trim(),
  );

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _onLabelChanged(String _) {
    _markDirty();
    _parseTimer?.cancel();
    _parseTimer = Timer(const Duration(milliseconds: 350), _reparse);
  }

  void _reparse() {
    if (!mounted) return;
    final result = LabelParser.parse(
      _label.text,
      today: _controller.today,
      order: _controller.settings.dateOrder,
    );
    setState(() {
      _labelRules = [
        for (final rule in result.rules)
          if (!_suppressed.contains(rule)) rule,
      ];
      _parseNotes = result.notes;
      if (result.openedOn != null && _openedOn == null) {
        _openedOn = result.openedOn;
      }
      if (result.purchasedOn != null) _purchasedOn = result.purchasedOn!;
    });
  }

  Future<void> _scan(ScanSource source) async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final text = await _scanner.scan(source);
      if (!mounted || text == null) return;
      final found = text.trim();
      if (found.isEmpty) {
        showMessage(context, context.strings.noTextFound);
        return;
      }
      final current = _label.text.trim();
      _label.text = current.isEmpty ? found : '$current\n$found';
      _dirty = true;
      _reparse();
      if (_labelRules.isEmpty) {
        showMessage(context, context.strings.noDatesFound);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        showMessage(
          context,
          context.strings.couldNotReadPhoto(error.message ?? error.code),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _addRule() async {
    final rule = await showRuleSheet(context, today: _controller.today);
    if (rule == null || !mounted) return;
    setState(() {
      _manualRules = [..._manualRules, rule];
      _dirty = true;
    });
  }

  Future<void> _editRule(LabelRule rule) async {
    final edited = await showRuleSheet(
      context,
      today: _controller.today,
      initial: rule,
    );
    if (edited == null || !mounted) return;
    setState(() {
      if (rule.source == RuleSource.label) {
        _suppressed.add(rule);
        _labelRules = _labelRules.where((r) => !identical(r, rule)).toList();
        _manualRules = [..._manualRules, edited];
      } else {
        _manualRules = [
          for (final r in _manualRules) identical(r, rule) ? edited : r,
        ];
      }
      _dirty = true;
    });
  }

  void _removeRule(LabelRule rule) {
    setState(() {
      if (rule.source == RuleSource.label) {
        _suppressed.add(rule);
        _labelRules = _labelRules.where((r) => !identical(r, rule)).toList();
      } else {
        _manualRules = _manualRules.where((r) => !identical(r, rule)).toList();
      }
      _dirty = true;
    });
  }

  Future<void> _pickPurchased() async {
    final picked = await pickCalendarDate(
      context,
      initial: _purchasedOn,
      today: _controller.today,
      helpText: context.strings.boughtOnHelp,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _purchasedOn = picked;
      _dirty = true;
    });
  }

  Future<void> _pickOpened() async {
    final picked = await pickCalendarDate(
      context,
      initial: _openedOn ?? _controller.today,
      today: _controller.today,
      helpText: context.strings.openedOnHelp,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _openedOn = picked;
      _dirty = true;
    });
  }

  Future<void> _pickOverride() async {
    final effective = ExpiryEngine.evaluate(_draft).date;
    final picked = await pickCalendarDate(
      context,
      initial: _overrideDate ?? effective ?? _controller.today,
      today: _controller.today,
      helpText: context.strings.goodUntilHelp,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _overrideDate = picked;
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = context.strings.giveItAName);
      return;
    }
    final navigator = Navigator.of(context);
    final firstItem = _controller.allItems.isEmpty;
    setState(() => _saving = true);
    try {
      await _controller.saveItem(_draft);
      if (firstItem && _controller.settings.digestEnabled) {
        await _controller.requestNotificationPermission();
      }
      _dirty = false;
      navigator.pop();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, context.strings.couldNotSave('$error'));
    }
  }

  Future<void> _runAction(_EditorAction action) async {
    final navigator = Navigator.of(context);
    final s = context.strings;
    switch (action) {
      case _EditorAction.used:
        await _controller.closeItem(_original.id, ItemStatus.used);
      case _EditorAction.discarded:
        await _controller.closeItem(_original.id, ItemStatus.discarded);
      case _EditorAction.delete:
        final confirmed = await confirmAction(
          context,
          title: s.deleteItemTitle(_original.name),
          message: s.deleteItemMessage,
          confirmLabel: s.delete,
          destructive: true,
        );
        if (!confirmed) return;
        await _controller.deleteItem(_original.id);
    }
    _dirty = false;
    navigator.pop();
  }

  Future<void> _confirmDiscard() async {
    final s = context.strings;
    final discard = await confirmAction(
      context,
      title: s.discardChangesTitle,
      message: s.discardChangesMessage,
      confirmLabel: s.discard,
      destructive: true,
    );
    if (discard && mounted) {
      _dirty = false;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).controller;
    final theme = Theme.of(context);
    final s = context.strings;
    final today = controller.today;
    final draft = _draft;
    final effective = ExpiryEngine.evaluate(draft);
    final outcomes = {
      for (final outcome in effective.outcomes) outcome.rule: outcome,
    };
    final rules = [..._labelRules, ..._manualRules];
    final defaultLead = controller.settings.leadDays;
    final lead = _leadDays ?? defaultLead;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew ? s.addItem : s.editItem),
          actions: [
            if (!_isNew)
              PopupMenuButton<_EditorAction>(
                tooltip: s.more,
                onSelected: _runAction,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _EditorAction.used,
                    child: Text(s.markUsedUp),
                  ),
                  PopupMenuItem(
                    value: _EditorAction.discarded,
                    child: Text(s.markThrownOut),
                  ),
                  PopupMenuItem(
                    value: _EditorAction.delete,
                    child: Text(s.delete),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextField(
              controller: _name,
              autofocus: _isNew && widget.initialScan == null,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: s.nameLabel,
                hintText: s.nameHint,
                errorText: _nameError,
              ),
              onChanged: (_) {
                _markDirty();
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 12),
            SpotChips(
              selected: _spot,
              onSelected: (spot) => setState(() {
                _spot = spot;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 16),
            EffectiveDateCard(
              item: draft,
              effective: effective,
              today: today,
              leadDays: lead,
            ),
            _Heading(s.labelHeading),
            TextField(
              controller: _label,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                labelText: s.labelFieldLabel,
                hintText: s.labelFieldHint,
                alignLabelWithHint: true,
              ),
              onChanged: _onLabelChanged,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _scanning ? null : () => _scan(ScanSource.camera),
                  icon: _scanning
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_camera_outlined),
                  label: Text(s.scanLabel),
                ),
                OutlinedButton.icon(
                  onPressed: _scanning
                      ? null
                      : () => _scan(ScanSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(s.fromPhoto),
                ),
              ],
            ),
            if (rules.isNotEmpty) const SizedBox(height: 8),
            for (final rule in rules)
              _RuleRow(
                rule: rule,
                outcome: outcomes[rule],
                today: today,
                onTap: () => _editRule(rule),
                onRemove: () => _removeRule(rule),
              ),
            for (final note in _parseNotes) _NoteLine(s.parseNote(note)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _addRule,
                icon: const Icon(Icons.add),
                label: Text(s.addDateOrShelfLife),
              ),
            ),
            _Heading(s.datesHeading),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.shopping_bag_outlined),
              title: Text(s.bought),
              subtitle: Text(s.dateWithWeekday(_purchasedOn, today: today)),
              onTap: _pickPurchased,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.lock_open_outlined),
              title: Text(s.opened),
              subtitle: Text(
                _openedOn == null
                    ? s.stillSealed
                    : s.openedTapToChange(
                        s.dateWithWeekday(_openedOn!, today: today),
                      ),
              ),
              value: _openedOn != null,
              onChanged: (opened) => setState(() {
                _openedOn = opened ? today : null;
                _dirty = true;
              }),
            ),
            if (_openedOn != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _pickOpened,
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: Text(s.changeOpeningDate),
                ),
              ),
            _Heading(s.reminderHeading),
            _LeadDaysRow(
              value: lead,
              isDefault: _leadDays == null,
              onChanged: (value) => setState(() {
                _leadDays = value == defaultLead ? null : value;
                _dirty = true;
              }),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit_calendar_outlined),
              title: Text(
                _overrideDate == null
                    ? s.useMyOwnDate
                    : s.myOwnDate(s.dateWithWeekday(_overrideDate!, today: today)),
              ),
              subtitle: Text(s.ownDateSubtitle),
              trailing: _overrideDate == null
                  ? null
                  : IconButton(
                      tooltip: s.backToLabelDates,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _overrideDate = null;
                        _dirty = true;
                      }),
                    ),
              onTap: _pickOverride,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: s.notesLabel),
              onChanged: (_) => _markDirty(),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 16),
              Text(
                s.addedOn(
                  s.shortDate(
                    CalendarDate.fromDateTime(_original.createdAt),
                    today: today,
                  ),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(_isNew ? s.saveItem : s.saveChanges),
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.rule,
    required this.outcome,
    required this.today,
    required this.onTap,
    required this.onRemove,
  });

  final LabelRule rule;
  final RuleOutcome? outcome;
  final CalendarDate today;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    final state = outcome?.state;
    final needsInput =
        state == OutcomeState.needsProductionDate ||
        state == OutcomeState.needsShelfLife;
    final snippet = rule.snippet;
    final String subtitle;
    if (state == OutcomeState.needsProductionDate) {
      subtitle = s.tapToAddProductionDate;
    } else if (state == OutcomeState.needsShelfLife) {
      subtitle = s.tapToAddShelfLife;
    } else if (rule.source == RuleSource.label && snippet != null) {
      subtitle = s.fromTheLabel(snippet);
    } else {
      subtitle = s.addedByYou;
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        needsInput ? Icons.error_outline : ruleIcon(rule),
        color: needsInput ? theme.colorScheme.error : null,
      ),
      title: Text(s.ruleTitle(rule, today)),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        tooltip: s.remove,
        icon: const Icon(Icons.close),
        onPressed: onRemove,
      ),
      onTap: onTap,
    );
  }
}

class _NoteLine extends StatelessWidget {
  const _NoteLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Warn me 2 days before", with minus and plus buttons.
class _LeadDaysRow extends StatelessWidget {
  const _LeadDaysRow({
    required this.value,
    required this.isDefault,
    required this.onChanged,
  });

  final int value;
  final bool isDefault;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.notifications_outlined),
      title: Text(s.leadDaysTitle(value)),
      subtitle: Text(isDefault ? s.appDefault : s.justForThisItem),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: s.fewerDays,
            icon: const Icon(Icons.remove),
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
          ),
          IconButton(
            tooltip: s.moreDays,
            icon: const Icon(Icons.add),
            onPressed: value < AppSettings.maxLeadDays
                ? () => onChanged(value + 1)
                : null,
          ),
        ],
      ),
    );
  }
}
