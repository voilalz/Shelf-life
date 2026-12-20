import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/date_text.dart';
import '../domain/digest.dart';
import '../domain/effective_date.dart';
import '../domain/item.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shelf-life'),
        actions: [
          IconButton(
            tooltip: 'Daily digest',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _push(context, const DigestPage()),
          ),
          PopupMenuButton<_MenuAction>(
            tooltip: 'More',
            onSelected: (action) {
              switch (action) {
                case _MenuAction.history:
                  _push(context, const HistoryPage());
                case _MenuAction.settings:
                  _push(context, const SettingsPage());
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: _MenuAction.history, child: Text('History')),
              PopupMenuItem(
                value: _MenuAction.settings,
                child: Text('Settings'),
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
              label: const Text('Add item'),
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
  final choice = await showModalBottomSheet<_AddChoice>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Scan a label'),
            subtitle: const Text('Photograph the dates on the pack'),
            onTap: () => Navigator.of(sheetContext).pop(_AddChoice.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Read a saved photo'),
            onTap: () => Navigator.of(sheetContext).pop(_AddChoice.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Type it in'),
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

enum _Section {
  expired('Expired'),
  today('Last day today'),
  tomorrow('Tomorrow'),
  week('Within a week'),
  later('Later'),
  sealed('Counts down once opened'),
  undated('Needs a date');

  const _Section(this.title);

  final String title;
}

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
    final today = controller.today;
    final rows = [
      for (final item in controller.activeItems)
        _Row(item, controller.effectiveDateOf(item), controller.urgencyOf(item)),
    ];
    final notices = <Widget>[
      if (controller.recoveryNote != null)
        _Notice(icon: Icons.warning_amber_outlined, text: controller.recoveryNote!),
      if (rows.isNotEmpty &&
          controller.settings.digestEnabled &&
          controller.notificationsAllowed == false)
        _Notice(
          icon: Icons.notifications_off_outlined,
          text: 'Notifications are off, so the daily digest cannot reach you.',
          action: TextButton(
            onPressed: controller.requestNotificationPermission,
            child: const Text('Allow'),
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
      children.add(SectionHeader('${section.title} · ${sectionRows.length}'));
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
    final item = row.item;
    final effective = row.effective;
    final date = effective.date;
    final scheme = Theme.of(context).colorScheme;
    final String when;
    if (date != null) {
      when = DateText.withWeekday(date, today: today);
    } else if (row.urgency == Urgency.waiting) {
      when = 'Sealed';
    } else {
      when = 'No date yet';
    }
    final reason = effective.isOverride
        ? 'Your own date'
        : effective.deciding?.explain(
                today: today,
                openedOn: item.openedOn,
                purchasedOn: item.purchasedOn,
              ) ??
              (effective.waitingForOpening.isNotEmpty
                  ? effective.waitingForOpening.first.explain(today: today)
                  : 'Tap to add a date');
    final canMarkOpened = item.openedOn == null && item.hasOpeningRule;

    return Dismissible(
      key: ValueKey('item-${item.id}'),
      background: _SwipeBackground(
        color: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        icon: Icons.check,
        label: 'Used up',
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _SwipeBackground(
        color: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
        icon: Icons.delete_outline,
        label: 'Thrown out',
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
                    ? '${item.name} used up'
                    : '${item.name} thrown out',
              ),
              action: SnackBarAction(
                label: 'Undo',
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
          '$when · ${item.spot.label}\n$reason',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: canMarkOpened
            ? IconButton(
                tooltip: 'Opened today',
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
                              ? '${item.name} marked opened'
                              : '${item.name} opened. Good until ${DateText.withWeekday(newDate, today: today)}.',
                        ),
                        action: SnackBarAction(
                          label: 'Undo',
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
    final settings = controller.settings;
    final today = controller.today;
    final ScheduledDigest? next = controller.plannedDigests.isEmpty
        ? null
        : controller.plannedDigests.first;
    final String title;
    final String subtitle;
    if (!settings.digestEnabled) {
      title = 'Daily digest is off';
      subtitle = 'Turn it on in Settings to get one message a day.';
    } else if (next == null) {
      title = 'Nothing to report for now';
      subtitle =
          'Nothing reaches its date in the next ${DigestPlanner.horizonDays} days.';
    } else {
      final day = CalendarDate.fromDateTime(next.fireAt);
      final clock = TimeOfDay.fromDateTime(next.fireAt).format(context);
      final dayName = DateText.digestDay(day, today);
      final when = dayName == 'Today' || dayName == 'Tomorrow'
          ? dayName.toLowerCase()
          : 'on $dayName';
      title = 'Next digest $when at $clock';
      subtitle = next.digest.title;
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
            'Your shelf is empty',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Scan a label or type what it says. Shelf-life turns every date on '
            'it into one effective expiry date, and sends one digest a day '
            'before anything lapses.',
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
            label: const Text('Scan a label'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _push(context, const ItemEditorPage()),
            child: const Text('Type it in instead'),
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
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final spot in StorageSpot.values)
          ChoiceChip(
            avatar: Icon(spotIcon(spot), size: 18),
            label: Text(spot.label),
            selected: spot == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(spot),
          ),
      ],
    );
  }
}
