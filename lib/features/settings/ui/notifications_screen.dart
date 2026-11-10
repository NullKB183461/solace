import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/settings_cubit.dart';
import 'widgets/settings_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  Future<void> _pickTime(BuildContext context, SettingsState s) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: s.reminderTime,
    );
    if (picked != null && context.mounted) {
      context.read<SettingsCubit>().setReminderTime(picked);
    }
  }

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
                    onChanged: cubit.setDailyReminder,
                  ),
                  if (s.dailyReminder)
                    SettingsTile(
                      icon: Icons.schedule_rounded,
                      title: 'Reminder time',
                      subtitle: s.reminderTime.format(context),
                      onTap: () => _pickTime(context, s),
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
                  'These preferences are saved in this preview. Real device notifications '
                  'will be connected together with the backend.',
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
