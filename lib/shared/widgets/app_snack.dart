import 'package:flutter/material.dart';

import '../../core/core.dart';

enum SnackKind { info, success, error }

/// The message on screen, as returned by [AppSnack.show]; its `closed`
/// future completes once it has gone (timed out, tapped, or replaced).
typedef AppSnackController =
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason>;

/// Friendly floating feedback messages.
///
/// Conventions used across the app:
/// * success: short confirmation ("Entry saved").
/// * error: what went wrong in plain words, with **Retry** when the action
///   can simply be tried again; the person's input is always kept.
/// * delete: "… deleted" with **Undo** (journal: see `deleteJournalEntry`).
/// Messages with an action stay longer so there is time to reach it, then
/// go away like the rest. Only one message shows at a time: a new one
/// replaces whatever is on screen.
class AppSnack {
  /// How long a message without an action stays up.
  static const Duration duration = Duration(seconds: 3);

  /// How long a message with an action (Undo, Retry) stays up.
  static const Duration actionDuration = Duration(seconds: 6);

  static AppSnackController show(
    BuildContext context,
    String message, {
    SnackKind kind = SnackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final p = context.palette;
    final icon = kind == SnackKind.success
        ? Icons.check_circle_rounded
        : kind == SnackKind.error
        ? Icons.error_rounded
        : Icons.info_rounded;
    final iconColor = kind == SnackKind.error ? p.danger : p.moonGlow;
    final textColor = p.isDark ? p.textPrimary : p.textOnPrimary;
    // Flutter keeps a message with an action up until it is tapped unless
    // told otherwise, so set it here: it times out, except for people
    // using a screen reader, who may need longer to reach the action.
    // Theirs stays, with a close button.
    final keep =
        actionLabel != null && MediaQuery.accessibleNavigationOf(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    return messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        // Opaque: the dark surface is slightly see-through, which let the
        // Journal's Write button show behind "Undo".
        backgroundColor: (p.isDark ? p.surface : p.textPrimary).withValues(
          alpha: 1,
        ),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 96),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        duration: actionLabel == null ? duration : actionDuration,
        persist: keep,
        showCloseIcon: keep,
        closeIconColor: textColor,
        content: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium?.copyWith(color: textColor),
              ),
            ),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: p.moonGlow,
                onPressed: onAction ?? () {},
              ),
      ),
    );
  }
}
