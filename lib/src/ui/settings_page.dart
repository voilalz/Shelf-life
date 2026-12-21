import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/settings.dart';
import '../l10n/localizations.dart';
import '../state/shelf_controller.dart';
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
    final s = context.strings;
    final digestTime = TimeOfDay(
      hour: settings.digestHour,
      minute: settings.digestMinute,
    );
    final lead = settings.leadDays;

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // First, so that someone who picked a language they cannot read
          // finds the way back without reading anything.
          SectionHeader(s.languageHeading),
          _LanguageTile(controller: controller),
          SectionHeader(s.dailyDigest),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(s.sendDailyDigest),
            subtitle: Text(s.sendDailyDigestSubtitle),
            value: settings.digestEnabled,
            onChanged: (enabled) => controller.updateSettings(
              settings.copyWith(digestEnabled: enabled),
            ),
          ),
          ListTile(
            enabled: settings.digestEnabled,
            leading: const Icon(Icons.schedule),
            title: Text(s.time),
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
            title: Text(s.warnMe),
            subtitle: Text(s.warnMeSubtitle(lead)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: s.fewerDays,
                  icon: const Icon(Icons.remove),
                  onPressed: settings.digestEnabled && lead > 0
                      ? () => controller.updateSettings(
                          settings.copyWith(leadDays: lead - 1),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: s.moreDays,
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
              title: Text(s.notificationsBlocked),
              subtitle: Text(s.notificationsBlockedSubtitle),
              trailing: FilledButton.tonal(
                onPressed: controller.requestNotificationPermission,
                child: Text(s.allow),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.send_outlined),
            title: Text(s.sendTestDigest),
            subtitle: Text(s.sendTestDigestSubtitle),
            onTap: () async {
              await controller.sendTestDigest();
              if (context.mounted) {
                showMessage(context, context.strings.testDigestSent);
              }
            },
          ),
          SectionHeader(s.readingLabelsHeading),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              s.dateOrderExplainer,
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
                    title: Text(s.dateOrderName(order)),
                    subtitle: Text(s.dateOrderExample(order.example)),
                  ),
              ],
            ),
          ),
          SectionHeader(s.yourDataHeading),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: Text(s.exportBackup),
            subtitle: Text(s.exportBackupSubtitle),
            onTap: () => exportBackup(context, controller),
          ),
          ListTile(
            leading: const Icon(Icons.restore_page_outlined),
            title: Text(s.importBackup),
            subtitle: Text(s.importBackupSubtitle),
            onTap: () => importBackup(context, controller),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(s.history),
            subtitle: Text(s.historyCount(controller.historyItems.length)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
            ),
          ),
          SectionHeader(s.aboutHeading),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(s.staysOnPhone),
            subtitle: Text(s.staysOnPhoneBody),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Shelf-life 1.0'),
            subtitle: Text(s.aboutBody),
          ),
        ],
      ),
    );
  }
}

/// The current language, which opens the list of languages.
class _LanguageTile extends StatelessWidget {
  const _LanguageTile({required this.controller});

  final ShelfController controller;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final choice = controller.settings.language;
    final system = controller.systemLanguage;
    return ListTile(
      leading: const Icon(Icons.language),
      title: choice == AppLanguage.system
          ? Text(s.languageSystemChoice(system.nativeName))
          : Text(choice.nativeName, locale: choice.locale),
      subtitle: Text(s.languageNote),
      onTap: () async {
        final picked = await showDialog<AppLanguage>(
          context: context,
          builder: (_) => _LanguageDialog(
            selected: choice,
            systemLanguage: system,
          ),
        );
        if (picked != null && picked != choice) {
          await controller.setLanguage(picked);
        }
      },
    );
  }
}

/// Every language, each named in itself so that anyone can find theirs,
/// with its name in the current language underneath. Picking one closes
/// the dialog.
class _LanguageDialog extends StatelessWidget {
  const _LanguageDialog({required this.selected, required this.systemLanguage});

  final AppLanguage selected;
  final AppLanguage systemLanguage;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final shown = s.language;
    return AlertDialog(
      title: Text(s.languageHeading),
      contentPadding: const EdgeInsets.only(top: 12, bottom: 8),
      content: SingleChildScrollView(
        child: RadioGroup<AppLanguage>(
          groupValue: selected,
          onChanged: (language) => Navigator.of(context).pop(language),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<AppLanguage>(
                value: AppLanguage.system,
                title: Text(s.languageSystemDefault),
                subtitle: Text(
                  systemLanguage.nativeName,
                  locale: systemLanguage.locale,
                ),
              ),
              for (final language in AppLanguage.translations)
                RadioListTile<AppLanguage>(
                  value: language,
                  // The name in its own language is drawn with that
                  // language's glyphs: 中文 and 日本語 share characters
                  // whose shapes differ.
                  title: Text(language.nativeName, locale: language.locale),
                  subtitle: language == shown
                      ? null
                      : Text(s.languageName(language)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
      ],
    );
  }
}
