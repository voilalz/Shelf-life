import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/date_text.dart';
import '../domain/item.dart';
import 'widgets.dart';

enum _HistoryAction { restore, delete }

/// Items marked used up or thrown out, which can be put back.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).controller;
    final items = controller.historyItems;
    final today = controller.today;
    final theme = Theme.of(context);
    final used = items.where((item) => item.status == ItemStatus.used).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final confirmed = await confirmAction(
                  context,
                  title: 'Clear history?',
                  message:
                      'All ${items.length} used up and thrown out items will '
                      'be deleted for good.',
                  confirmLabel: 'Clear',
                  destructive: true,
                );
                if (confirmed) await controller.clearHistory();
              },
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Items you mark used up or thrown out appear here.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.builder(
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      '$used used up, ${items.length - used} thrown out',
                      style: theme.textTheme.titleSmall,
                    ),
                  );
                }
                final item = items[index - 1];
                final closed = CalendarDate.fromDateTime(
                  item.closedOn ?? item.updatedAt,
                );
                final wasUsed = item.status == ItemStatus.used;
                return ListTile(
                  leading: Icon(
                    wasUsed ? Icons.check_circle_outline : Icons.delete_outline,
                  ),
                  title: Text(item.name),
                  subtitle: Text(
                    '${wasUsed ? 'Used up' : 'Thrown out'} '
                    '${DateText.short(closed, today: today)} · ${item.spot.label}',
                  ),
                  trailing: PopupMenuButton<_HistoryAction>(
                    tooltip: 'Options',
                    onSelected: (action) async {
                      if (action == _HistoryAction.restore) {
                        await controller.reopenItem(item.id);
                        if (context.mounted) {
                          showMessage(context, '${item.name} is back on the shelf');
                        }
                      } else {
                        await controller.deleteItem(item.id);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _HistoryAction.restore,
                        child: Text('Put back on the shelf'),
                      ),
                      PopupMenuItem(
                        value: _HistoryAction.delete,
                        child: Text('Delete for good'),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
