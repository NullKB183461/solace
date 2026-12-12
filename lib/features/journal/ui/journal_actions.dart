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
/// editor) so they behave the same. The entry leaves the list and Undo is
/// offered at once, before the server confirms (offline, that is only
/// later). The calling screen may close right after this is called
/// (messages are shown app-wide).
///
/// Deleting another entry while the message is up updates it ("2 entries
/// deleted"), and its Undo brings back all of them. Once the message has
/// gone (after [AppSnack.actionDuration]), the entries stay deleted.
Future<bool> deleteJournalEntry(
  BuildContext context,
  JournalEntry entry,
) async {
  final cubit = context.read<JournalCubit>();
  final host = Navigator.of(context).context;
  final listed = cubit.state.entries.any((e) => e.id == entry.id);
  final deleting = cubit.delete(entry.id);
  if (listed && host.mounted) _offerUndo(host, cubit);
  try {
    await deleting;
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
  return true;
}

/// The message currently offering Undo, if any. Only this one may end the
/// chance to undo when it goes; an older one, replaced by an updated
/// count, must not.
AppSnackController? _undoMessage;

void _offerUndo(BuildContext host, JournalCubit cubit) {
  final count = cubit.undoableCount;
  if (count == 0) return;
  _track(
    AppSnack.show(
      host,
      count == 1 ? 'Entry deleted' : '$count entries deleted',
      actionLabel: 'Undo',
      onAction: () => _undo(host, cubit),
    ),
    cubit,
  );
}

Future<void> _undo(BuildContext host, JournalCubit cubit) async {
  try {
    await cubit.undoDeletes();
  } catch (_) {
    // What could not be saved is still undoable while this shows.
    if (!host.mounted) return;
    _track(
      AppSnack.show(
        host,
        "Couldn't bring it back. Please try again.",
        kind: SnackKind.error,
        actionLabel: 'Retry',
        onAction: () => _undo(host, cubit),
      ),
      cubit,
    );
  }
}

void _track(AppSnackController message, JournalCubit cubit) {
  _undoMessage = message;
  message.closed.then((_) {
    if (_undoMessage != message) return;
    _undoMessage = null;
    cubit.forgetDeleted();
  });
}
