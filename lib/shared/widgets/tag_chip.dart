import 'package:flutter/material.dart';

import '../../core/core.dart';
import 'pressable_scale.dart';

/// Pill-shaped chip for tags, categories and filters.
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.leading,
    this.small = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Shown before the label instead of [icon] (for example a mood face).
  final Widget? leading;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.accentText : p.textSecondary;
    final chip = AnimatedContainer(
      duration: AppMotion.fast,
      padding: EdgeInsets.symmetric(
        horizontal: small ? 11 : 15,
        vertical: small ? 5 : 9,
      ),
      decoration: BoxDecoration(
        color: selected ? p.primary.withValues(alpha: 0.16) : p.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: selected ? p.primary : p.border,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: small ? 13 : 16, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: (small ? context.text.labelSmall : context.text.labelMedium)
                ?.copyWith(color: fg),
          ),
        ],
      ),
    );
    return onTap == null
        ? chip
        : PressableScale(onTap: onTap, scale: 0.95, child: chip);
  }
}
