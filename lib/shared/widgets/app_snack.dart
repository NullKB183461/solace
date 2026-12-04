import 'package:flutter/material.dart';

import '../../core/core.dart';

enum SnackKind { info, success, error }

/// Friendly floating feedback messages.
///
/// Conventions used across the app:
/// * success: short confirmation ("Entry saved").
/// * error: what went wrong in plain words, with **Retry** when the action
///   can simply be tried again; the person's input is always kept.
/// * delete: "… deleted" with **Undo** (see [showUndo]).
/// Messages with an action stay longer so there is time to reach it.
class AppSnack {
  static void show(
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
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: p.isDark ? p.surface : p.textPrimary,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 96),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        duration: Duration(seconds: actionLabel == null ? 3 : 6),
        content: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium?.copyWith(
                  color: p.isDark ? p.textPrimary : p.textOnPrimary,
                ),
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

  /// "[message]" with Undo. If undoing fails, says so and offers Retry.
  /// Safe to use from a screen that closes right after (the message is
  /// shown app-wide).
  static void showUndo(
    BuildContext context,
    String message, {
    required Future<void> Function() undo,
  }) {
    final host = Navigator.of(context).context;
    Future<void> attempt() async {
      try {
        await undo();
      } catch (_) {
        if (!host.mounted) return;
        show(
          host,
          "Couldn't bring it back. Please try again.",
          kind: SnackKind.error,
          actionLabel: 'Retry',
          onAction: attempt,
        );
      }
    }

    show(context, message, actionLabel: 'Undo', onAction: attempt);
  }
}
