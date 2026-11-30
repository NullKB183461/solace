import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/settings_cubit.dart';
import 'widgets/journal_reminder_section.dart';
import 'widgets/settings_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Notifications',
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) {
          final cubit = context.read<SettingsCubit>();
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              24 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              SettingsGroup(
                title: 'Reminders',
                children: [
                  SettingsSwitchTile(
                    icon: Icons.edit_calendar_rounded,
                    title: 'Daily reminder',
                    subtitle: 'A gentle nudge to write or check in',
                    value: s.dailyReminder,
                    onChanged: (v) => setJournalReminder(context, v),
                  ),
                  if (s.dailyReminder)
                    SettingsTile(
                      icon: Icons.schedule_rounded,
                      title: 'Reminder time',
                      subtitle: s.reminderTime.format(context),
                      onTap: () => pickJournalReminderTime(context),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              SettingsGroup(
                title: 'Updates',
                children: [
                  SettingsSwitchTile(
                    icon: Icons.insights_rounded,
                    title: 'Weekly summary',
                    subtitle: 'A calm look back at your week',
                    value: s.weeklySummary,
                    onChanged: cubit.setWeeklySummary,
                  ),
                  SettingsSwitchTile(
                    icon: Icons.spa_outlined,
                    title: 'Gentle nudges',
                    subtitle: 'Occasional kind reminders to pause',
                    value: s.gentleNudges,
                    onChanged: cubit.setGentleNudges,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'The daily reminder is the same journal reminder found under Account. '
                  'Weekly summaries and gentle nudges are saved as preferences and are not '
                  'sent as notifications yet.',
                  style: context.text.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
