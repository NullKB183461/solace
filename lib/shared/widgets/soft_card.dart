import 'package:flutter/material.dart';

import '../../core/core.dart';
import 'pressable_scale.dart';

/// Layered surface with a hairline border and a soft, plum-tinted shadow.
/// [raised] adds a gentle neumorphic highlight on the top-left edge.
/// [borderColor] replaces the hairline colour, e.g. to flag an error.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.gradient,
    this.radius = AppRadius.lg,
    this.muted = false,
    this.raised = false,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final double radius;
  final bool muted;
  final bool raised;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (muted ? p.surfaceMuted : p.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 26,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
          if (raised)
            BoxShadow(
              color: p.highlight,
              blurRadius: 10,
              offset: const Offset(-4, -4),
            ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return PressableScale(onTap: onTap, scale: 0.985, child: box);
  }
}
