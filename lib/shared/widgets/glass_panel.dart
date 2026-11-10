import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/core.dart';

/// Frosted-glass surface for floating elements (nav bar, chat input).
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = AppRadius.xl,
    this.blur = 18,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: p.glass,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: p.glassBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}
