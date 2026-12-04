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
    final ok = await confirmDialog(
      context,
      title: 'Sign out?',
      message: 'You can sign back in any time.',
      confirmLabel: 'Sign out',
    );
    if (!ok || !context.mounted) return;
    final nav = context.read<NavCubit>();
    final auth = context.read<AuthCubit>();
    AppRouter.popToRoot(context);
    nav.goTo(NavCubit.home);
    await auth.signOut();
  }

  static Future<void> deleteAccount(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'This permanently deletes your account, journal, moods, conversations '
          'and everything Alex remembers. It cannot be undone.',
      confirmLabel: 'Delete account',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final nav = context.read<NavCubit>();
    final auth = context.read<AuthCubit>();
    final journal = context.read<JournalCubit>();
    // Captured now: once the account is gone nobody is signed in.
    final draftsOwner = journal.draftUserId;
    final error = await auth.deleteAccount();
    if (error == null) {
      // Remove unsaved journal drafts kept on this device.
      await journal.discardAllDrafts(userId: draftsOwner);
    }
    if (!context.mounted) return;
    if (error != null) {
      AppSnack.show(context, error, kind: SnackKind.error);
      return;
    }
    AppRouter.popToRoot(context);
    nav.goTo(NavCubit.home);
  }
}
