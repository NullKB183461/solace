import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../../authentication/account_actions.dart';
import '../../authentication/cubit/auth_cubit.dart';
import 'widgets/change_password_sheet.dart';
import 'widgets/journal_reminder_section.dart';
import 'widgets/settings_widgets.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final p = context.palette;
    final text = context.text;

    Widget info(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: text.bodySmall)),
          Expanded(child: Text(value, style: text.titleSmall)),
        ],
      ),
    );

    return ScreenScaffold(
      title: 'Account',
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          24 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Column(
              children: [
                info('Name', user?.name ?? '-'),
                Divider(height: 1, color: p.border),
                info('Email', user?.email ?? '-'),
                Divider(height: 1, color: p.border),
                info(
                  'Member since',
                  user == null ? '-' : AppDates.longDate(user.joinedAt),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const JournalReminderSection(),
          const SizedBox(height: 22),
          SettingsGroup(
            children: [
              SettingsTile(
                icon: Icons.key_rounded,
                title: 'Change password',
                onTap: () => showSoftSheet<void>(
                  context,
                  builder: (_) => const ChangePasswordSheet(),
                ),
              ),
              SettingsTile(
                icon: Icons.logout_rounded,
                title: 'Sign out',
                onTap: () => AccountActions.signOut(context),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SettingsGroup(
            title: 'Danger zone',
            children: [
              SettingsTile(
                icon: Icons.person_remove_outlined,
                title: 'Delete account',
                subtitle: 'Removes your account permanently',
                destructive: true,
                onTap: () => AccountActions.deleteAccount(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
