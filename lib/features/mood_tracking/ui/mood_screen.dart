import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/mood_cubit.dart';
import 'widgets/mood_charts.dart';

enum _Range { week, month }

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  final _note = TextEditingController();
  final Set<String> _emotions = {};
  Mood? _mood;
  bool _saving = false;
  bool _synced = false;
  _Range _range = _Range.week;

  @override
  void initState() {
    super.initState();
    _syncFrom(context.read<MoodCubit>().state);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// Fill the check-in with today's saved entry, once, when data arrives.
  void _syncFrom(MoodState s) {
    if (_synced || s.status != LoadStatus.ready) return;
    _synced = true;
    final today = s.today;
    if (today != null) {
      _mood = today.mood;
      _emotions
        ..clear()
        ..addAll(today.emotions);
      _note.text = today.note;
    }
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
    setState(() => _saving = false);
    Haptics.success();
    AppSnack.show(
      context,
      updating ? 'Check-in updated' : 'Check-in saved',
      kind: SnackKind.success,
    );
  }

  Future<void> _delete(MoodEntry entry) async {
    final cubit = context.read<MoodCubit>();
    final removed = await cubit.delete(entry.id);
    if (!mounted || removed == null) return;
    AppSnack.show(
      context,
      'Check-in removed',
      actionLabel: 'Undo',
      onAction: () => cubit.restore(removed),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const TabHeader(
              title: 'Mood',
              subtitle: 'However you feel is welcome here',
            ),
            Expanded(
              child: BlocConsumer<MoodCubit, MoodState>(
                listener: (context, s) => setState(() => _syncFrom(s)),
                builder: (context, state) {
                  return ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      4,
                      AppSpacing.screen,
                      AppSpacing.navClearance +
                          12 +
                          MediaQuery.of(context).viewInsets.bottom,
                    ),
                    children: [
                      _checkInCard(context, state),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          const Expanded(
                            child: SectionHeader(title: 'Insights'),
                          ),
                          _RangeToggle(
                            range: _range,
                            onChanged: (r) => setState(() => _range = r),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _insights(context, state),
                      const SizedBox(height: 28),
                      const SectionHeader(title: 'History'),
                      const SizedBox(height: 14),
                      ..._history(context, state),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- check-in
  Widget _checkInCard(BuildContext context, MoodState state) {
    final p = context.palette;
    final text = context.text;
    final hasToday = state.today != null;

    return SoftCard(
      padding: const EdgeInsets.all(20),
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

  // ---------------------------------------------------------------- insights
  Widget _insights(BuildContext context, MoodState state) {
    if (state.status == LoadStatus.loading) {
      return const Shimmer(
        child: Column(
          children: [
            SkeletonBox(height: 70, radius: 20),
            SizedBox(height: 14),
            SkeletonBox(height: 170, radius: 22),
          ],
        ),
      );
    }
    if (state.status == LoadStatus.error) {
      return SoftCard(
        child: Column(
          children: [
            Text(
              "We couldn't load your insights.",
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              compact: true,
              expand: false,
              variant: AppButtonVariant.soft,
              onPressed: context.read<MoodCubit>().load,
            ),
          ],
        ),
      );
    }

    final stats = state.stats;
    final today = AppDates.dateOnly(DateTime.now());
    final isWeek = _range == _Range.week;
    final start = isWeek
        ? AppDates.startOfWeek(today)
        : today.subtract(const Duration(days: 29));
    final days = isWeek ? 7 : 30;
    final logs = stats.between(start, start.add(Duration(days: days)));
    final average = stats.average(logs);
    final top = stats.topEmotion(logs);
    final values = stats.dailyAverages(start, days);

    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isWeek ? 'This week' : 'Last 30 days',
            style: context.text.labelSmall,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Average',
                  child: average == null
                      ? Text('-', style: context.text.titleLarge)
                      : Row(
                          children: [
                            MoodFace(mood: Mood.fromScore(average), size: 28),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                Mood.fromScore(average).label,
                                style: context.text.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              Expanded(
                child: _StatTile(
                  label: 'Check-ins',
                  child: Text('${logs.length}', style: context.text.titleLarge),
                ),
              ),
              Expanded(
                child: _StatTile(
                  label: 'Top feeling',
                  child: Text(
                    top ?? '-',
                    style: context.text.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No check-ins in this period yet.',
                  style: context.text.bodyMedium?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
            )
          else if (isWeek)
            MoodWeekBars(scores: values, start: start)
          else
            MoodTrendChart(values: values, start: start),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- history
  List<Widget> _history(BuildContext context, MoodState state) {
    final p = context.palette;
    final text = context.text;
    if (state.status == LoadStatus.loading) {
      return const [EntryListSkeleton(count: 3)];
    }
    if (state.entries.isEmpty) {
      return const [
        EmptyState(
          kind: IllustrationKind.flower,
          title: 'No check-ins yet',
          message: 'Your first check-in will bloom here.',
        ),
      ];
    }
    return [
      for (final entry in state.entries.take(14))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Dismissible(
            key: ValueKey(entry.id),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => _delete(entry),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              decoration: BoxDecoration(
                color: p.danger.withOpacity(0.16),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Icon(Icons.delete_outline_rounded, color: p.danger),
            ),
            child: SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MoodFace(mood: entry.mood, size: 46),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppDates.relativeDay(entry.date)} · ${AppDates.time(entry.date)}',
                          style: text.titleSmall,
                        ),
                        Text(entry.mood.label, style: text.bodySmall),
                        if (entry.emotions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final e in entry.emotions)
                                TagChip(label: e, small: true),
                            ],
                          ),
                        ],
                        if (entry.note.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            entry.note,
                            style: text.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 32,
          child: Align(alignment: Alignment.centerLeft, child: child),
        ),
        const SizedBox(height: 4),
        Text(label, style: context.text.labelSmall),
      ],
    );
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.range, required this.onChanged});

  final _Range range;
  final ValueChanged<_Range> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget segment(String label, _Range value) {
      final selected = range == value;
      return PressableScale(
        onTap: () => onChanged(value),
        scale: 0.96,
        child: AnimatedContainer(
          duration: AppMotion.medium,
          curve: AppMotion.smooth,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: context.text.labelMedium?.copyWith(
              color: selected ? p.textOnPrimary : p.textSecondary,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment('Week', _Range.week),
          segment('Month', _Range.month),
        ],
      ),
    );
  }
}
