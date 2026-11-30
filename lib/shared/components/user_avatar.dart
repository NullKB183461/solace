import 'package:flutter/material.dart';

import '../../core/core.dart';

/// Gradient circle with the person's initial.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.initial, this.size = 48});

  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SolaceColors.lilac, SolaceColors.plum],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.7),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: SolaceColors.plum.withValues(alpha: 0.3),
            blurRadius: 16,
            spreadRadius: -2,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        initial,
        style: context.text.headlineSmall?.copyWith(
          color: SolaceColors.cream,
          fontSize: size * 0.46,
          height: 1,
        ),
      ),
    );
  }
}
