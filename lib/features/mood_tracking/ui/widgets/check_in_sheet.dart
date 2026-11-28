import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/mood_cubit.dart';

/// Today's check-in (mood, feelings, note). Opens from the calendar's day
/// details for today; pre-filled when a check-in already exists.
Future<void> showCheckInSheet(BuildContext context) =>
    showSoftSheet<void>(context, builder: (_) => const _CheckInSheet());

class _CheckInSheet extends StatefulWidget {
  const _CheckInSheet();

  @override
  State<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<_CheckInSheet> {
  final _note = TextEditingController();
  final Set<String> _emotions = {};
  Mood? _mood;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = context.read<MoodCubit>().state.today;
    if (today != null) {
      _mood = today.mood;
      _emotions.addAll(today.emotions);
      _note.text = today.note;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final mood = _mood;
    if (mood == null) {
      Haptics.medium();
      AppSnack.show(
        context,
        'Pick the face that fits best first.',
        kind: SnackKind.error,
      );
      return;
    }
    final cubit = context.read<MoodCubit>();
    final updating = cubit.state.today != null;
    setState(() => _saving = true);
    try {
      await cubit.logToday(
        mood,
        emotions: _emotions.toList(),
        note: _note.text.trim(),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnack.show(
        context,
        "Couldn't save your check-in.",
        kind: SnackKind.error,
      );
      return;
    }
    if (!mounted) return;
    Haptics.success();
    // Show via the app-level messenger before this sheet's context goes away.
    AppSnack.show(
      context,
      updating ? 'Check-in updated' : 'Check-in saved',
      kind: SnackKind.success,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final hasToday = context.read<MoodCubit>().state.today != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hasToday ? "Today's check-in" : 'How are you feeling today?',
            style: text.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            hasToday
                ? 'You can update it any time today.'
                : 'Tap the face that fits best.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 22),
          MoodSelector(
            selected: _mood,
            onChanged: (m) => setState(() => _mood = m),
          ),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.smooth,
            alignment: Alignment.topCenter,
            child: _mood == null
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 26),
                      Text('What is behind it?', style: text.labelMedium),
                      for (final group
                          in AppContent.emotionCategories.entries) ...[
                        const SizedBox(height: 14),
                        Text(
                          group.key.toUpperCase(),
                          style: text.labelSmall?.copyWith(letterSpacing: 1.2),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in group.value)
                              TagChip(
                                label: e,
                                selected: _emotions.contains(e),
                                onTap: () => setState(() {
                                  if (!_emotions.remove(e)) _emotions.add(e);
                                }),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 22),
                      AppTextField(
                        label: 'Note (optional)',
                        hint: 'Anything you want to remember?',
                        controller: _note,
                        minLines: 2,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 20),
                      AppButton(
                        label: hasToday ? 'Update check-in' : 'Save check-in',
                        icon: Icons.check_rounded,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
