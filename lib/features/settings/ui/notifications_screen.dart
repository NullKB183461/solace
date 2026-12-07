import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../core/di/app_dependencies.dart';
import '../../../shared/shared.dart';
import '../cubit/settings_cubit.dart';
import 'widgets/settings_widgets.dart';

/// The one place notifications are managed. Every switch here schedules
/// (or cancels) real notifications on the device; see NotificationService
/// and the notification sync in app.dart.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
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
        .notifications
        .notificationsAllowed();
    if (mounted && allowed != _allowed) setState(() => _allowed = allowed);
  }

  /// Turning a notification on asks for permission first; if the user
  /// refuses, it stays off.
  Future<void> _set(
    bool enabled,
    void Function(bool) apply, {
    required String onMessage,
  }) async {
    if (!enabled) {
      apply(false);
      return;
    }
    final allowed = await context
        .read<AppDependencies>()
        .notifications
        .requestPermission();
    if (!mounted) return;
    if (!allowed) {
      setState(() => _allowed = false);
      AppSnack.show(
        context,
        'Notifications are blocked for Solace. Allow them in your phone settings first.',
        kind: SnackKind.error,
      );
      return;
    }
    setState(() => _allowed = true);
    apply(true);
    AppSnack.show(context, onMessage, kind: SnackKind.success);
  }

  Future<void> _pickTime(SettingsCubit cubit) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: cubit.state.reminderTime,
      helpText: 'Daily reminder time',
    );
    if (picked == null || !mounted) return;
    cubit.setReminderTime(picked);
    if (cubit.state.dailyReminder) {
      AppSnack.show(
        context,
        'Reminder moved to ${picked.format(context)}.',
        kind: SnackKind.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Notifications',
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) {
          final cubit = context.read<SettingsCubit>();
          final p = context.palette;
          final time = s.reminderTime.format(context);
          final anyOn = s.dailyReminder || s.weeklySummary || s.gentleNudges;
          final blocked = anyOn && !_allowed;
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
                    onChanged: (v) => _set(
                      v,
                      cubit.setDailyReminder,
                      onMessage: "Reminder on. We'll nudge you every day at $time.",
                    ),
                  ),
                  if (s.dailyReminder)
                    SettingsTile(
                      icon: Icons.schedule_rounded,
                      title: 'Reminder time',
                      subtitle: time,
                      onTap: () => _pickTime(cubit),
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
                    subtitle: 'Sunday evening, a calm look back at your week',
                    value: s.weeklySummary,
                    onChanged: (v) => _set(
                      v,
                      cubit.setWeeklySummary,
                      onMessage: "Weekly summary on. Look out for it Sunday evening.",
                    ),
                  ),
                  SettingsSwitchTile(
                    icon: Icons.spa_outlined,
                    title: 'Gentle nudges',
                    subtitle: 'A few kind reminders to pause each week',
                    value: s.gentleNudges,
                    onChanged: (v) => _set(
                      v,
                      cubit.setGentleNudges,
                      onMessage: "Gentle nudges on. We'll check in a few times a week.",
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      blocked
                          ? Icons.notifications_off_outlined
                          : Icons.info_outline_rounded,
                      size: 16,
                      color: blocked ? p.danger : p.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        blocked
                            ? 'Notifications are turned off for Solace in your phone settings, so none of these can appear until you allow them.'
                            : 'Notifications are scheduled on this phone, so they arrive even when '
                                  "you're offline. The daily reminder comes at the time you choose, the "
                                  'weekly summary on Sunday evenings, and gentle nudges on Tuesday, '
                                  'Thursday and Saturday.\n\nNotifications never include your journal '
                                  'text or notes. With Hide entry previews on, the weekly summary '
                                  'leaves out your counts and moods too.',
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
      ),
    );
  }
}
