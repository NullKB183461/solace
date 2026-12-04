import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/mood_cubit.dart';
import 'check_in_sheet.dart';

/// Today's check-in in one tap: pick a face and it is saved. Feelings and a
/// note can be added afterwards, never required. Once checked in, shows the
/// mood with a way to add details or change it.
///
/// Used on Home and at the top of the Mood tab so both behave the same.
class TodayCheckIn extends StatefulWidget {
  const TodayCheckIn({super.key, this.compact = false});

  /// Smaller faces for the Home card.
  final bool compact;

  @override
  State<TodayCheckIn> createState() => _TodayCheckInState();
}

class _TodayCheckInState extends State<TodayCheckIn> {
  /// The face being saved right now.
  Mood? _saving;

  Future<void> _quickLog(Mood mood) async {
    if (_saving != null) return;
    final cubit = context.read<MoodCubit>();
    setState(() => _saving = mood);
    try {
      await cubit.logToday(mood);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = null);
      Haptics.medium();
      AppSnack.show(
        context,
        "Couldn't save your check-in. Please try again.",
        kind: SnackKind.error,
        actionLabel: 'Retry',
        onAction: () {
          if (mounted) _quickLog(mood);
        },
      );
      return;
    }
    if (!mounted) return;
    setState(() => _saving = null);
    Haptics.success();
    AppSnack.show(
      context,
      'Checked in: ${mood.label}',
      kind: SnackKind.success,
      actionLabel: 'Add details',
      onAction: () {
        if (mounted) showCheckInSheet(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final status = context.select((MoodCubit c) => c.state.status);
    final today = context.select((MoodCubit c) => c.state.today);

    if (status == LoadStatus.loading && today == null) {
      return const Shimmer(child: SkeletonBox(height: 92, radius: 20));
    }
    if (status == LoadStatus.error && today == null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              "We couldn't load today's check-in.",
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          AppButton(
            label: 'Try again',
            variant: AppButtonVariant.ghost,
            compact: true,
            expand: false,
            onPressed: context.read<MoodCubit>().load,
          ),
        ],
      );
    }

    if (today == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How are you feeling right now?',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 14),
          MoodSelector(
            compact: widget.compact,
            selected: _saving,
            onChanged: _quickLog,
          ),
          const SizedBox(height: 10),
          Text(
            'One tap is enough. Feelings and notes are optional.',
            style: text.bodySmall,
          ),
        ],
      );
    }

    final hasDetails = today.emotions.isNotEmpty || today.note.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MoodFace(mood: today.mood, size: widget.compact ? 56 : 60),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Feeling ${today.mood.label.toLowerCase()}',
                    style: text.titleLarge,
                  ),
                  Text(
                    '${today.mood.blurb} · ${AppDates.time(today.date)}',
                    style: text.bodyMedium?.copyWith(color: p.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (today.emotions.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in today.emotions) TagChip(label: e, small: true),
            ],
          ),
        ],
        const SizedBox(height: 8),
        AppButton(
          label: hasDetails ? 'Edit check-in' : 'Add feelings or a note',
          icon: hasDetails ? Icons.edit_rounded : Icons.add_rounded,
          variant: AppButtonVariant.ghost,
          compact: true,
          expand: false,
          onPressed: () => showCheckInSheet(context),
        ),
      ],
    );
  }
}
