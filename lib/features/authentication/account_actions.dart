import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/core.dart';
import '../../shared/shared.dart';
import '../journal/cubit/journal_cubit.dart';
import '../shell/nav_cubit.dart';
import 'cubit/auth_cubit.dart';

/// Sign-out and account deletion, usable from any screen.
class AccountActions {
  static Future<void> signOut(BuildContext context) async {
    final hasDrafts = context.read<JournalCubit>().state.drafts.isNotEmpty;
    final ok = await confirmDialog(
      context,
      title: 'Sign out?',
      message: hasDrafts
          ? 'You can sign back in any time. Your unsaved journal drafts stay '
                'on this phone, so they are here when you do.'
          : 'You can sign back in any time.',
      confirmLabel: 'Sign out',
    );
    if (!ok || !context.mounted) return;
    final auth = context.read<AuthCubit>();
    // Changes made offline only exist on this phone until they sync.
    if (!await auth.changesSynced()) {
      if (!context.mounted) return;
      final anyway = await confirmDialog(
        context,
        title: "Some changes haven't synced",
        message:
            "You seem to be offline, and some recent changes are only on this "
            "phone. If you sign out now, they'll be lost. Stay signed in until "
            "you're back online to keep them.",
        confirmLabel: 'Sign out anyway',
        cancelLabel: 'Stay signed in',
        destructive: true,
      );
      if (!anyway) return;
    }
    if (!context.mounted) return;
    final nav = context.read<NavCubit>();
    AppRouter.popToRoot(context);
    nav.goTo(NavCubit.home);
    await auth.signOut();
  }

  static Future<void> deleteAccount(BuildContext context) async {
    final nav = context.read<NavCubit>();
    final auth = context.read<AuthCubit>();
    final journal = context.read<JournalCubit>();
    // Captured now: once the account is gone nobody is signed in.
    final draftsOwner = journal.draftUserId;
    final deleted = await confirmWithPassword(
      context,
      title: 'Delete your account?',
      message: 'This permanently deletes:',
      points: const [
        'Your account and sign-in',
        'Every journal entry and mood check-in',
        'All conversations with Alex and everything Alex remembers',
        'Your daily reflections, profile and settings',
        'Unsaved drafts and reminders on this phone',
      ],
      confirmLabel: 'Delete account',
      onConfirm: (password) => auth.deleteAccount(password),
    );
    if (!deleted) return;
    // Remove unsaved journal drafts kept on this device.
    await journal.discardAllDrafts(userId: draftsOwner);
    if (!context.mounted) return;
    AppRouter.popToRoot(context);
    nav.goTo(NavCubit.home);
    AppSnack.show(
      context,
      'Your account and data have been deleted',
      kind: SnackKind.success,
    );
  }
}
