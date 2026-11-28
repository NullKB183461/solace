import 'package:flutter/material.dart';

import '../../core/core.dart';

enum SnackKind { info, success, error }

/// Friendly floating feedback messages.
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
        duration: const Duration(seconds: 3),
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
}
