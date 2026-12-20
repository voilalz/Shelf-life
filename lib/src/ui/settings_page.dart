import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/settings.dart';
import 'backup_actions.dart';
import 'history_page.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).controller;
    final settings = controller.settings;
    final theme = Theme.of(context);
    final digestTime = TimeOfDay(
      hour: settings.digestHour,
      minute: settings.digestMinute,
    );
    final lead = settings.leadDays;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const SectionHeader('Daily digest'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Send a daily digest'),
            subtitle: const Text(
              'At most one message a day, and only when something is close '
              'to its date',
            ),
            value: settings.digestEnabled,
            onChanged: (enabled) => controller.updateSettings(
              settings.copyWith(digestEnabled: enabled),
            ),
          ),
          ListTile(
            enabled: settings.digestEnabled,
            leading: const Icon(Icons.schedule),
            title: const Text('Time'),
            subtitle: Text(digestTime.format(context)),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: digestTime,
              );
              if (picked == null) return;
              await controller.updateSettings(
                settings.copyWith(
                  digestHour: picked.hour,
                  digestMinute: picked.minute,
                ),
              );
            },
          ),
          ListTile(
            enabled: settings.digestEnabled,
            leading: const Icon(Icons.alarm_outlined),
            title: const Text('Warn me'),
            subtitle: Text(
              lead == 0
                  ? 'On the last day only'
                  : '$lead ${lead == 1 ? 'day' : 'days'} before, and on the day',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Fewer days',
                  icon: const Icon(Icons.remove),
                  onPressed: settings.digestEnabled && lead > 0
                      ? () => controller.updateSettings(
                          settings.copyWith(leadDays: lead - 1),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: 'More days',
                  icon: const Icon(Icons.add),
                  onPressed:
                      settings.digestEnabled && lead < AppSettings.maxLeadDays
                      ? () => controller.updateSettings(
                          settings.copyWith(leadDays: lead + 1),
                        )
                      : null,
                ),
              ],
            ),
          ),
          if (controller.notificationsAllowed == false)
            ListTile(
              leading: Icon(
                Icons.notifications_off_outlined,
                color: theme.colorScheme.error,
              ),
              title: const Text('Notifications are blocked'),
              subtitle: const Text('Allow them so the digest can reach you'),
              trailing: FilledButton.tonal(
                onPressed: controller.requestNotificationPermission,
                child: const Text('Allow'),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.send_outlined),
            title: const Text('Send a test digest'),
            subtitle: const Text("Posts today's digest now"),
            onTap: () async {
              await controller.sendTestDigest();
              if (context.mounted) showMessage(context, 'Test digest sent');
            },
          ),
          const SectionHeader('Reading labels'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'How to read all-number dates such as 03/04/2027, where either '
              'part could be the month.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          RadioGroup<DateOrder>(
            groupValue: settings.dateOrder,
            onChanged: (order) {
              if (order != null) {
                controller.updateSettings(settings.copyWith(dateOrder: order));
              }
            },
            child: Column(
              children: [
                for (final order in DateOrder.values)
                  RadioListTile<DateOrder>(
                    value: order,
                    title: Text(order.label),
                    subtitle: Text('${order.example} is 31 December 2026'),
                  ),
              ],
            ),
          ),
          const SectionHeader('Your data'),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Export a backup'),
            subtitle: const Text('Save every item and setting as one file'),
            onTap: () => exportBackup(context, controller),
          ),
          ListTile(
            leading: const Icon(Icons.restore_page_outlined),
            title: const Text('Import a backup'),
            subtitle: const Text('Merge or restore a Shelf-life backup file'),
            onTap: () => importBackup(context, controller),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('History'),
            subtitle: Text(
              '${controller.historyItems.length} used up or thrown out',
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
            ),
          ),
          const SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Everything stays on this phone'),
            subtitle: Text(
              'No account and no internet access. Labels are read on the '
              'device, and backups go only where you save them.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Shelf-life 1.0'),
            subtitle: Text(
              'The effective date is the earliest of every rule on the label: '
              'printed dates, time once opened, and production date plus '
              'shelf life.',
            ),
          ),
        ],
      ),
    );
  }
}
