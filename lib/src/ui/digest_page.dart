import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain/calendar_date.dart';
import '../domain/digest.dart';
import '../l10n/localizations.dart';
import 'widgets.dart';

/// Shows exactly which digests are scheduled and what each will say.
class DigestPage extends StatelessWidget {
  const DigestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).controller;
    final settings = controller.settings;
    final theme = Theme.of(context);
    final s = context.strings;
    final today = controller.today;
    final plan = controller.plannedDigests;
    final time = TimeOfDay(
      hour: settings.digestHour,
      minute: settings.digestMinute,
    ).format(context);
    final lead = settings.leadDays;

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(
          s.digestExplainer(time, lead),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ];
    if (!settings.digestEnabled) {
      children.add(
        ListTile(
          leading: const Icon(Icons.notifications_paused_outlined),
          title: Text(s.digestTurnedOff),
          subtitle: Text(s.turnItOnInSettings),
        ),
      );
    } else if (plan.isEmpty) {
      children.add(
        ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(s.nothingScheduled),
          subtitle: Text(s.nothingInHorizon(DigestPlanner.horizonDays)),
        ),
      );
    } else {
      for (final scheduled in plan.take(21)) {
        children.add(
          _DigestCard(scheduled: scheduled, today: today, time: time),
        );
      }
    }
    final error = controller.scheduleError;
    if (error != null) {
      children.add(
        ListTile(
          leading: Icon(Icons.error_outline, color: theme.colorScheme.error),
          title: Text(s.couldNotSchedule),
          subtitle: Text(error),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.dailyDigest)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: children,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await controller.sendTestDigest();
          if (context.mounted) {
            showMessage(context, context.strings.todaysDigestSent);
          }
        },
        icon: const Icon(Icons.send_outlined),
        label: Text(s.sendNow),
      ),
    );
  }
}

class _DigestCard extends StatelessWidget {
  const _DigestCard({
    required this.scheduled,
    required this.today,
    required this.time,
  });

  final ScheduledDigest scheduled;
  final CalendarDate today;
  final String time;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.strings;
    final digest = scheduled.digest;
    final dayLabel = s.digestCardDay(digest.day, today);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$dayLabel · $time',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(s.digestTitle(digest), style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              for (final line in s.digestLines(digest))
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(line, style: theme.textTheme.bodyMedium),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
