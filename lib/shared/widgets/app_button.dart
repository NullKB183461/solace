import 'package:flutter/material.dart';

import '../../core/core.dart';
import 'pressable_scale.dart';

enum AppButtonVariant { primary, soft, outline, ghost, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null && !loading;
    final radius = BorderRadius.circular(18);

    Color fg;
    BoxDecoration decoration;
    switch (variant) {
      case AppButtonVariant.primary:
        fg = p.textOnPrimary;
        decoration = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.primary, p.primaryDeep],
          ),
          borderRadius: radius,
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: p.primary.withValues(alpha: 0.35),
                    blurRadius: 18,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        );
        break;
      case AppButtonVariant.soft:
        fg = p.plum;
        decoration = BoxDecoration(
          color: p.accent.withValues(alpha: 0.22),
          borderRadius: radius,
          border: Border.all(color: p.accent.withValues(alpha: 0.55)),
        );
        break;
      case AppButtonVariant.outline:
        fg = p.textPrimary;
        decoration = BoxDecoration(
          color: p.surfaceMuted,
          borderRadius: radius,
          border: Border.all(color: p.border, width: 1.2),
        );
        break;
      case AppButtonVariant.ghost:
        fg = p.accentText;
        decoration = BoxDecoration(borderRadius: radius);
        break;
      case AppButtonVariant.danger:
        fg = p.danger;
        decoration = BoxDecoration(
          color: p.danger.withValues(alpha: 0.12),
          borderRadius: radius,
          border: Border.all(color: p.danger.withValues(alpha: 0.35)),
        );
        break;
    }

    final Widget lead = loading
        ? SizedBox(
            key: const ValueKey('spinner'),
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : (icon != null
              ? Icon(icon, key: const ValueKey('icon'), size: 19, color: fg)
              : const SizedBox.shrink(key: ValueKey('none')));

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedSwitcher(duration: AppMotion.fast, child: lead),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelLarge?.copyWith(color: fg),
          ),
        ),
      ],
    );

    return Opacity(
      opacity: (onPressed == null && !loading) ? 0.5 : 1,
      child: PressableScale(
        onTap: enabled ? onPressed : null,
        child: Container(
          height: compact ? 46 : 56,
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 22),
          decoration: decoration,
          child: Center(widthFactor: expand ? null : 1, child: row),
        ),
      ),
    );
  }
}
