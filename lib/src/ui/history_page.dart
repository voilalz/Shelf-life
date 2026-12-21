import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/item.dart';
import '../l10n/localizations.dart';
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
    final s = context.strings;
    final used = items.where((item) => item.status == ItemStatus.used).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.history),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              tooltip: s.clearHistory,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final confirmed = await confirmAction(
                  context,
                  title: s.clearHistoryTitle,
                  message: s.clearHistoryMessage(items.length),
                  confirmLabel: s.clear,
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
                  s.historyEmpty,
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
                      s.historySummary(used, items.length - used),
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
                    s.historyLine(
                      used: wasUsed,
                      date: s.shortDate(closed, today: today),
                      spot: s.spotName(item.spot),
                    ),
                  ),
                  trailing: PopupMenuButton<_HistoryAction>(
                    tooltip: s.options,
                    onSelected: (action) async {
                      if (action == _HistoryAction.restore) {
                        await controller.reopenItem(item.id);
                        if (context.mounted) {
                          showMessage(
                            context,
                            context.strings.backOnShelf(item.name),
                          );
                        }
                      } else {
                        await controller.deleteItem(item.id);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: _HistoryAction.restore,
                        child: Text(s.putBackOnShelf),
                      ),
                      PopupMenuItem(
                        value: _HistoryAction.delete,
                        child: Text(s.deleteForGood),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
