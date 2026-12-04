import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/journal_cubit.dart';

/// Asks before deleting [entry] (what happens, and that it can be undone).
Future<bool> confirmDeleteEntry(BuildContext context) => confirmDialog(
  context,
  title: 'Delete this entry?',
  message: 'You can undo right after, but it will be gone once the message disappears.',
  confirmLabel: 'Delete',
  destructive: true,
);

/// Deletes [entry] and offers Undo. If it fails, the entry stays, the
/// reason is explained and Retry is offered. Returns true when deleted.
///
/// Used everywhere an entry can be deleted (list swipe, entry page,
/// editor) so they behave the same. The entry leaves the list at once;
/// the calling screen may close right after this is called (messages are
/// shown app-wide).
Future<bool> deleteJournalEntry(
  BuildContext context,
  JournalEntry entry,
) async {
  final cubit = context.read<JournalCubit>();
  final host = Navigator.of(context).context;
  try {
    await cubit.delete(entry.id);
  } catch (_) {
    if (host.mounted) {
      AppSnack.show(
        host,
        "Couldn't delete this entry. Check your connection and try again.",
        kind: SnackKind.error,
        actionLabel: 'Retry',
        onAction: () {
          if (host.mounted) deleteJournalEntry(host, entry);
        },
      );
    }
    return false;
  }
  if (host.mounted) {
    AppSnack.showUndo(host, 'Entry deleted', undo: () => cubit.restore(entry));
  }
  return true;
}
