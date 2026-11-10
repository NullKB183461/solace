import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../authentication/account_actions.dart';
import '../../authentication/cubit/auth_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../../settings/ui/about_screen.dart';
import '../../settings/ui/account_screen.dart';
import '../../settings/ui/appearance_screen.dart';
import '../../settings/ui/notifications_screen.dart';
import '../../settings/ui/privacy_screen.dart';
import '../../settings/ui/widgets/settings_widgets.dart';
import 'widgets/edit_profile_sheet.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final journal = context.watch<JournalCubit>().state;
    final mood = context.watch<MoodCubit>().state;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const TabHeader(title: 'You', subtitle: 'Your space, your pace'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  4,
                  AppSpacing.screen,
                  AppSpacing.navClearance + 12,
                ),
                children: [
                  if (user != null) _ProfileCard(user: user),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          value: journal.status == LoadStatus.ready
                              ? '${journal.entries.length}'
                              : '-',
                          label: 'Entries',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          value: journal.status == LoadStatus.ready
                              ? '${journal.streak}'
                              : '-',
                          label: 'Day streak',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          value: mood.status == LoadStatus.ready
                              ? '${mood.entries.length}'
                              : '-',
                          label: 'Check-ins',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  SettingsGroup(
                    title: 'Preferences',
                    children: [
                      SettingsTile(
                        icon: Icons.palette_outlined,
                        title: 'Appearance',
                        subtitle: 'Light, dark or follow your device',
                        onTap: () =>
                            AppRouter.push(context, const AppearanceScreen()),
                      ),
                      SettingsTile(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notifications',
                        subtitle: 'Reminders and summaries',
                        onTap: () => AppRouter.push(
                          context,
                          const NotificationsScreen(),
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.lock_outline_rounded,
                        title: 'Privacy',
                        subtitle: 'Previews and your data',
                        onTap: () =>
                            AppRouter.push(context, const PrivacyScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SettingsGroup(
                    title: 'Account',
                    children: [
                      SettingsTile(
                        icon: Icons.manage_accounts_outlined,
                        title: 'Account',
                        subtitle: 'Email, password, deletion',
                        onTap: () =>
                            AppRouter.push(context, const AccountScreen()),
                      ),
                      SettingsTile(
                        icon: Icons.info_outline_rounded,
                        title: 'About Solace',
                        subtitle: 'Version and important notes',
                        onTap: () =>
                            AppRouter.push(context, const AboutScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Sign out',
                    icon: Icons.logout_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: () => AccountActions.signOut(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          UserAvatar(initial: user.initial, size: 92),
          const SizedBox(height: 14),
          Text(
            user.name,
            style: text.headlineMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            user.email,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          if (user.bio.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              user.bio,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Member since ${AppDates.monthYear(user.joinedAt)}',
            style: text.bodySmall,
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Edit profile',
            icon: Icons.edit_rounded,
            variant: AppButtonVariant.soft,
            compact: true,
            expand: false,
            onPressed: () => showSoftSheet<void>(
              context,
              builder: (_) => EditProfileSheet(user: user),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Text(value, style: context.text.headlineMedium),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.text.labelSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
