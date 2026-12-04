import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../authentication/ui/widgets/auth_layout.dart';
import '../../cubit/mood_cubit.dart';

/// Today's check-in (mood, then optional feelings and note). Pre-filled
/// when a check-in already exists; [mood] preselects a face.
///
/// Closing the sheet without saving (back, drag down, tap outside) keeps
/// what was chosen for the rest of the day, so reopening picks it up.
Future<void> showCheckInSheet(BuildContext context, {Mood? mood}) =>
    showSoftSheet<void>(context, builder: (_) => _CheckInSheet(mood: mood));

/// Feeling groups ordered so the ones most likely to fit [mood] come first.
List<MapEntry<String, List<String>>> emotionGroupsFor(Mood? mood) {
  final groups = AppContent.emotionCategories.entries.toList();
  final order = switch (mood) {
    Mood.joyful || Mood.calm => ['Uplifting', 'Steady', 'Heavy'],
    Mood.okay || null => ['Steady', 'Uplifting', 'Heavy'],
    Mood.low || Mood.stressed => ['Heavy', 'Steady', 'Uplifting'],
  };
  int rank(String key) {
    final i = order.indexOf(key);
    return i == -1 ? order.length : i;
  }

  return groups..sort((a, b) => rank(a.key).compareTo(rank(b.key)));
}

class _CheckInSheet extends StatefulWidget {
  const _CheckInSheet({this.mood});

  final Mood? mood;

  @override
  State<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<_CheckInSheet> {
  late final MoodCubit _cubit = context.read<MoodCubit>();
  final _note = TextEditingController();
  final Set<String> _emotions = {};
  Mood? _mood;
  bool _saving = false;
  bool _saved = false;

  /// Shown inside the sheet: a snackbar would sit under it, out of reach.
  String? _error;

  /// The error and save button, kept in view when an error appears.
  final _actionsKey = GlobalKey();

  /// Picked up from an earlier, unfinished visit.
  bool _resumed = false;

  /// What the sheet started from (today's saved check-in, or nothing).
  Mood? _baseMood;
  Set<String> _baseEmotions = const {};
  String _baseNote = '';

  @override
  void initState() {
    super.initState();
    final today = _cubit.state.today;
    _baseMood = today?.mood;
    _baseEmotions = {...?today?.emotions};
    _baseNote = today?.note ?? '';

    final pending = _cubit.pendingCheckIn;
    if (pending != null && widget.mood == null) {
      _mood = pending.mood;
      _emotions.addAll(pending.emotions);
      _note.text = pending.note;
      _resumed = true;
    } else {
      _mood = _baseMood;
      _emotions.addAll(_baseEmotions);
      _note.text = _baseNote;
    }
    _mood = widget.mood ?? _mood;
  }

  bool get _changed =>
      _mood != _baseMood ||
      _note.text.trim() != _baseNote.trim() ||
      _emotions.length != _baseEmotions.length ||
      !_emotions.containsAll(_baseEmotions);

  @override
  void dispose() {
    // Closed without saving: keep the choices for when it reopens today.
    if (!_saved) {
      _cubit.pendingCheckIn = _changed
          ? PendingCheckIn(
              mood: _mood,
              emotions: _emotions.toList(),
              note: _note.text,
              startedAt: DateTime.now(),
            )
          : null;
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final mood = _mood;
    // The save button only appears once a face is picked.
    if (mood == null) return;
    if (_saving) return;
    final cubit = _cubit;
    final updating = cubit.state.today != null;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await cubit.logToday(
        mood,
        emotions: _emotions.toList(),
        note: _note.text.trim(),
      );
    } catch (_) {
      if (!mounted) return;
      Haptics.medium();
      setState(() {
        _saving = false;
        _error =
            "Couldn't save your check-in. Your choices are still here; "
            'check your connection and try again.';
      });
      _revealActions();
      return;
    }
    if (!mounted) return;
    _saved = true;
    Haptics.success();
    // Show via the app-level messenger before this sheet's context goes away.
    AppSnack.show(
      context,
      updating ? 'Check-in updated' : 'Check-in saved',
      kind: SnackKind.success,
    );
    Navigator.of(context).pop();
  }

  /// The error grows in above the button and would push it below the
  /// fold: once it has, scroll so both are in view.
  void _revealActions() {
    Future<void>.delayed(AppMotion.medium, () {
      final target = _actionsKey.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.medium,
        curve: AppMotion.smooth,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final hasToday = _cubit.state.today != null;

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
            _resumed
                ? 'Picked up where you left off. Nothing is saved until you tap save.'
                : hasToday
                ? 'You can update it any time today.'
                : 'Tap the face that fits best. Everything else is optional.',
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
                      Text(
                        "What's behind it? (optional)",
                        style: text.labelMedium,
                      ),
                      for (final group in emotionGroupsFor(_mood)) ...[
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
                              Semantics(
                                button: true,
                                selected: _emotions.contains(e),
                                label: e,
                                excludeSemantics: true,
                                onTap: () => setState(() {
                                  if (!_emotions.remove(e)) _emotions.add(e);
                                }),
                                child: TagChip(
                                  label: e,
                                  selected: _emotions.contains(e),
                                  onTap: () => setState(() {
                                    if (!_emotions.remove(e)) _emotions.add(e);
                                  }),
                                ),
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
                      Column(
                        key: _actionsKey,
                        children: [
                          FormErrorBanner(message: _error),
                          AppButton(
                            label: _error != null
                                ? 'Try again'
                                : hasToday
                                ? 'Update check-in'
                                : 'Save check-in',
                            icon: _error != null
                                ? Icons.refresh_rounded
                                : Icons.check_rounded,
                            loading: _saving,
                            onPressed: _save,
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
