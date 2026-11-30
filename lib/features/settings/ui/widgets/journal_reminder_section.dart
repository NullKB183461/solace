import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../shared/shared.dart';
import '../../cubit/settings_cubit.dart';
import 'settings_widgets.dart';

/// Turns the daily journal reminder on or off. Turning it on asks for
/// notification permission first; if the user refuses, it stays off.
Future<void> setJournalReminder(BuildContext context, bool enabled) async {
  final cubit = context.read<SettingsCubit>();
  if (!enabled) {
    cubit.setDailyReminder(false);
    return;
  }
  final reminders = context.read<AppDependencies>().reminders;
  final allowed = await reminders.requestPermission();
  if (!context.mounted) return;
  if (!allowed) {
    AppSnack.show(
      context,
      'Notifications are blocked for Solace. Allow them in your phone settings to get reminders.',
      kind: SnackKind.error,
    );
    return;
  }
  cubit.setDailyReminder(true);
  AppSnack.show(
    context,
    "Reminder on. We'll nudge you at ${cubit.state.reminderTime.format(context)}.",
    kind: SnackKind.success,
  );
}

/// Lets the user pick the reminder time. Saved immediately.
Future<void> pickJournalReminderTime(BuildContext context) async {
  final cubit = context.read<SettingsCubit>();
  final picked = await showTimePicker(
    context: context,
    initialTime: cubit.state.reminderTime,
    helpText: 'Journal reminder time',
  );
  if (picked == null || !context.mounted) return;
  cubit.setReminderTime(picked);
  if (cubit.state.dailyReminder) {
    AppSnack.show(
      context,
      'Reminder moved to ${picked.format(context)}.',
      kind: SnackKind.success,
    );
  }
}

/// "Journal reminder" group for the Account screen.
class JournalReminderSection extends StatefulWidget {
  const JournalReminderSection({super.key});

  @override
  State<JournalReminderSection> createState() => _JournalReminderSectionState();
}

class _JournalReminderSectionState extends State<JournalReminderSection>
    with WidgetsBindingObserver {
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Re-check when returning from the system settings app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final allowed = await context
        .read<AppDependencies>()
        .reminders
        .notificationsAllowed();
    if (mounted && allowed != _allowed) setState(() => _allowed = allowed);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<SettingsCubit, SettingsState>(
      buildWhen: (a, b) =>
          a.dailyReminder != b.dailyReminder ||
          a.reminderTime != b.reminderTime,
      builder: (context, s) {
        final time = s.reminderTime.format(context);
        final blocked = s.dailyReminder && !_allowed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsGroup(
              title: 'Journal reminder',
              children: [
                SettingsSwitchTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Enable journal reminder',
                  subtitle: 'A gentle daily nudge to write',
                  value: s.dailyReminder,
                  onChanged: (v) async {
                    await setJournalReminder(context, v);
                    await _checkPermission();
                  },
                ),
                SettingsTile(
                  icon: Icons.schedule_rounded,
                  title: 'Reminder time',
                  subtitle: time,
                  onTap: () => pickJournalReminderTime(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    blocked
                        ? Icons.notifications_off_outlined
                        : s.dailyReminder
                        ? Icons.check_circle_outline_rounded
                        : Icons.nightlight_outlined,
                    size: 16,
                    color: blocked ? p.danger : p.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      blocked
                          ? 'Notifications are turned off for Solace in your phone settings, so reminders cannot appear.'
                          : s.dailyReminder
                          ? "You'll be reminded to journal every day at $time."
                          : 'Reminders are off. Turn them on to get a daily nudge at $time.',
                      style: context.text.bodySmall?.copyWith(
                        color: blocked ? p.danger : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
