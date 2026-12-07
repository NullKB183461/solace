import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../widgets/pressable_scale.dart';
import 'mood_face.dart';

/// Row of five expressive faces. The chosen face grows and glows.
class MoodSelector extends StatelessWidget {
  const MoodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final Mood? selected;
  final ValueChanged<Mood> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final faceSize = compact ? 44.0 : 56.0;
    return Row(
      children: [
        for (final mood in Mood.scale)
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == mood,
              label: mood.label,
              hint: mood.blurb,
              excludeSemantics: true,
              onTap: () => onChanged(mood),
              child: PressableScale(
                onTap: () => onChanged(mood),
                scale: 0.92,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: selected == mood ? 1.16 : 1,
                      duration: AppMotion.medium,
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: AppMotion.medium,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: selected == mood
                              ? [
                                  BoxShadow(
                                    color: moodColor(mood)
                                        .withValues(alpha: 0.75),
                                    blurRadius: 20,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : const [],
                        ),
                        child: Opacity(
                          opacity: selected == null || selected == mood
                              ? 1
                              : 0.55,
                          child: MoodFace(mood: mood, size: faceSize),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedDefaultTextStyle(
                      duration: AppMotion.fast,
                      style: (context.text.labelSmall ?? const TextStyle())
                          .copyWith(
                            color: selected == mood
                                ? p.textPrimary
                                : p.textSecondary,
                            fontWeight: selected == mood
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                      child: Text(
                        mood.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
