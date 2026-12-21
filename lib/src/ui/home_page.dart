import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/digest.dart';
import '../domain/effective_date.dart';
import '../domain/item.dart';
import '../l10n/localizations.dart';
import '../services/ocr_service.dart';
import '../state/shelf_controller.dart';
import 'digest_page.dart';
import 'history_page.dart';
import 'item_editor_page.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'widgets.dart';

enum _MenuAction { history, settings }

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).controller;
    final s = context.strings;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shelf-life'),
        actions: [
          IconButton(
            tooltip: s.dailyDigest,
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _push(context, const DigestPage()),
          ),
          PopupMenuButton<_MenuAction>(
            tooltip: s.more,
            onSelected: (action) {
              switch (action) {
                case _MenuAction.history:
                  _push(context, const HistoryPage());
                case _MenuAction.settings:
                  _push(context, const SettingsPage());
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: _MenuAction.history, child: Text(s.history)),
              PopupMenuItem(
                value: _MenuAction.settings,
                child: Text(s.settings),
              ),
            ],
          ),
        ],
      ),
      body: controller.isLoaded
          ? _ShelfView(controller: controller)
          : const Center(child: CircularProgressIndicator()),
      floatingActionButton: controller.isLoaded
          ? FloatingActionButton.extended(
              onPressed: () => showAddSheet(context),
              icon: const Icon(Icons.add),
              label: Text(s.addItem),
            )
          : null,
    );
  }
}

void _push(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

enum _AddChoice { camera, gallery, typing }

/// Asks how to add an item, then opens the editor.
Future<void> showAddSheet(BuildContext context) async {
  final s = context.strings;
  final choice = await showModalBottomSheet<_AddChoice>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(s.scanALabel),
            subtitle: Text(s.scanALabelSubtitle),
            onTap: () => Navigator.of(sheetContext).pop(_AddChoice.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(s.readASavedPhoto),
            onTap: () => Navigator.of(sheetContext).pop(_AddChoice.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: Text(s.typeItIn),
            onTap: () => Navigator.of(sheetContext).pop(_AddChoice.typing),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final source = switch (choice) {
    _AddChoice.camera => ScanSource.camera,
    _AddChoice.gallery => ScanSource.gallery,
    _AddChoice.typing => null,
  };
  _push(context, ItemEditorPage(initialScan: source));
}

enum _Section { expired, today, tomorrow, week, later, sealed, undated }

String _sectionTitle(ShelfStrings s, _Section section) => switch (section) {
  _Section.expired => s.sectionExpired,
  _Section.today => s.sectionToday,
  _Section.tomorrow => s.sectionTomorrow,
  _Section.week => s.sectionWithinAWeek,
  _Section.later => s.sectionLater,
  _Section.sealed => s.countsDownOnceOpened,
  _Section.undated => s.sectionNeedsADate,
};

class _Row {
  _Row(this.item, this.effective, this.urgency);

  final ShelfItem item;
  final EffectiveDate effective;
  final Urgency urgency;
}

class _ShelfView extends StatelessWidget {
  const _ShelfView({required this.controller});

  final ShelfController controller;

  _Section _sectionOf(_Row row, CalendarDate today) {
    final date = row.effective.date;
    if (date == null) {
      return row.urgency == Urgency.waiting ? _Section.sealed : _Section.undated;
    }
    final days = today.daysUntil(date);
    if (days < 0) return _Section.expired;
    if (days == 0) return _Section.today;
    if (days == 1) return _Section.tomorrow;
    if (days <= 7) return _Section.week;
    return _Section.later;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final today = controller.today;
    final rows = [
      for (final item in controller.activeItems)
        _Row(item, controller.effectiveDateOf(item), controller.urgencyOf(item)),
    ];
    final setAside = controller.setAsideFileName;
    final notices = <Widget>[
      if (setAside != null)
        _Notice(
          icon: Icons.warning_amber_outlined,
          text: s.recoveryNotice(setAside),
        ),
      if (rows.isNotEmpty &&
          controller.settings.digestEnabled &&
          controller.notificationsAllowed == false)
        _Notice(
          icon: Icons.notifications_off_outlined,
          text: s.notificationsOffNotice,
          action: TextButton(
            onPressed: controller.requestNotificationPermission,
            child: Text(s.allow),
          ),
        ),
    ];
    if (rows.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [...notices, const _EmptyShelf()],
      );
    }

    final sections = <_Section, List<_Row>>{};
    for (final row in rows) {
      sections.putIfAbsent(_sectionOf(row, today), () => []).add(row);
    }
    int byDate(_Row a, _Row b) {
      final ad = a.effective.date;
      final bd = b.effective.date;
      if (ad != null && bd != null && ad != bd) return ad.compareTo(bd);
      return a.item.name.toLowerCase().compareTo(b.item.name.toLowerCase());
    }

    final children = <Widget>[
      ...notices,
      _NextDigestCard(controller: controller),
    ];
    for (final section in _Section.values) {
      final sectionRows = sections[section];
      if (sectionRows == null) continue;
      sectionRows.sort(byDate);
      children.add(
        SectionHeader('${_sectionTitle(s, section)} · ${sectionRows.length}'),
      );
      for (final row in sectionRows) {
        children.add(_ItemRow(row: row, today: today, controller: controller));
      }
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: children,
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.row,
    required this.today,
    required this.controller,
  });

  final _Row row;
  final CalendarDate today;
  final ShelfController controller;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final item = row.item;
    final effective = row.effective;
    final date = effective.date;
    final scheme = Theme.of(context).colorScheme;
    final String when;
    if (date != null) {
      when = s.dateWithWeekday(date, today: today);
    } else if (row.urgency == Urgency.waiting) {
      when = s.sealed;
    } else {
      when = s.noDateYet;
    }
    final deciding = effective.deciding;
    final String reason;
    if (effective.isOverride) {
      reason = s.yourOwnDate;
    } else if (deciding != null) {
      reason = s.ruleSource(
        deciding.rule,
        today: today,
        openedOn: item.openedOn,
        purchasedOn: item.purchasedOn,
      );
    } else if (effective.waitingForOpening.isNotEmpty) {
      reason = s.ruleSource(effective.waitingForOpening.first.rule, today: today);
    } else {
      reason = s.tapToAddADate;
    }
    final canMarkOpened = item.openedOn == null && item.hasOpeningRule;

    return Dismissible(
      key: ValueKey('item-${item.id}'),
      background: _SwipeBackground(
        color: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        icon: Icons.check,
        label: s.usedUp,
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _SwipeBackground(
        color: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
        icon: Icons.delete_outline,
        label: s.thrownOut,
        alignment: Alignment.centerRight,
      ),
      onDismissed: (direction) {
        final status = direction == DismissDirection.startToEnd
            ? ItemStatus.used
            : ItemStatus.discarded;
        final messenger = ScaffoldMessenger.of(context);
        controller.closeItem(item.id, status);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                status == ItemStatus.used
                    ? s.itemUsedUp(item.name)
                    : s.itemThrownOut(item.name),
              ),
              action: SnackBarAction(
                label: s.undo,
                onPressed: () => controller.restoreItem(item),
              ),
            ),
          );
      },
      child: ListTile(
        leading: DaysBadge(
          urgency: row.urgency,
          daysLeft: date == null ? null : today.daysUntil(date),
        ),
        title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '$when · ${s.spotName(item.spot)}\n$reason',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: canMarkOpened
            ? IconButton(
                tooltip: s.openedToday,
                icon: const Icon(Icons.lock_open_outlined),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await controller.markOpened(item.id, today);
                  final updated = controller.itemById(item.id);
                  final newDate = updated == null
                      ? null
                      : controller.effectiveDateOf(updated).date;
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          newDate == null
                              ? s.itemMarkedOpened(item.name)
                              : s.itemOpenedGoodUntil(
                                  item.name,
                                  s.dateWithWeekday(newDate, today: today),
                                ),
                        ),
                        action: SnackBarAction(
                          label: s.undo,
                          onPressed: () => controller.restoreItem(item),
                        ),
                      ),
                    );
                },
              )
            : null,
        onTap: () => _push(context, ItemEditorPage(itemId: item.id)),
      ),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String label;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _NextDigestCard extends StatelessWidget {
  const _NextDigestCard({required this.controller});

  final ShelfController controller;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final settings = controller.settings;
    final today = controller.today;
    final ScheduledDigest? next = controller.plannedDigests.isEmpty
        ? null
        : controller.plannedDigests.first;
    final String title;
    final String subtitle;
    if (!settings.digestEnabled) {
      title = s.digestOff;
      subtitle = s.digestOffHint;
    } else if (next == null) {
      title = s.nothingToReport;
      subtitle = s.nothingInHorizon(DigestPlanner.horizonDays);
    } else {
      final day = CalendarDate.fromDateTime(next.fireAt);
      final clock = TimeOfDay.fromDateTime(next.fireAt).format(context);
      title = s.nextDigestTitle(day, today, clock);
      subtitle = s.digestTitle(next.digest);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card.outlined(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const DigestPage()),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card.filled(
        margin: EdgeInsets.zero,
        color: scheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Icon(icon, color: scheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: scheme.onTertiaryContainer),
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
      child: Column(
        children: [
          Icon(
            Icons.kitchen_outlined,
            size: 72,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            s.emptyShelfTitle,
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            s.emptyShelfBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _push(
              context,
              const ItemEditorPage(initialScan: ScanSource.camera),
            ),
            icon: const Icon(Icons.document_scanner_outlined),
            label: Text(s.scanALabel),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _push(context, const ItemEditorPage()),
            child: Text(s.typeItInInstead),
          ),
        ],
      ),
    );
  }
}

/// Picks a spot with chips.
class SpotChips extends StatelessWidget {
  const SpotChips({super.key, required this.selected, required this.onSelected});

  final StorageSpot selected;
  final ValueChanged<StorageSpot> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final spot in StorageSpot.values)
          ChoiceChip(
            avatar: Icon(spotIcon(spot), size: 18),
            label: Text(s.spotName(spot)),
            selected: spot == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(spot),
          ),
      ],
    );
  }
}
