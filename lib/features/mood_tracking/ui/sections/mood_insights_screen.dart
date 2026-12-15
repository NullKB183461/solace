import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/mood_cubit.dart';
import '../../cubit/mood_stats.dart';
import '../widgets/mood_charts.dart';

enum _Range { week, month }

/// Mood > Insights: what the check-ins of the week or last 30 days show.
class MoodInsightsScreen extends StatefulWidget {
  const MoodInsightsScreen({super.key});

  @override
  State<MoodInsightsScreen> createState() => _MoodInsightsScreenState();
}

class _MoodInsightsScreenState extends State<MoodInsightsScreen> {
  _Range _range = _Range.week;

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Insights',
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _RangeToggle(
              range: _range,
              onChanged: (r) => setState(() => _range = r),
            ),
          ),
          const SizedBox(height: 14),
          _insights(context, context.watch<MoodCubit>().state),
        ],
      ),
    );
  }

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
    final summary = MoodSummary.of(
      stats,
      start: start,
      days: days,
      periodName: isWeek ? 'this week' : 'in the last 30 days',
    );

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
          const SizedBox(height: 16),
          _SummaryText(summary: summary),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 20),
            if (isWeek)
              MoodWeekBars(scores: values, start: start)
            else
              MoodTrendChart(values: values, start: start),
            const SizedBox(height: 20),
            _MoodMix(counts: stats.distribution(logs)),
          ],
          const SizedBox(height: 14),
          Text(
            "Based only on what you've logged. A reflection, not a diagnosis.",
            style: context.text.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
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
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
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
      return Semantics(
        button: true,
        selected: selected,
        label: value == _Range.week ? 'This week' : 'Last 30 days',
        excludeSemantics: true,
        onTap: () => onChanged(value),
        child: PressableScale(
          onTap: () => onChanged(value),
          scale: 0.96,
          child: AnimatedContainer(
            duration: AppMotion.medium,
            curve: AppMotion.smooth,
            constraints: const BoxConstraints(minHeight: 42),
            alignment: Alignment.center,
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
          segment('30 days', _Range.month),
        ],
      ),
    );
  }
}

class _SummaryText extends StatelessWidget {
  const _SummaryText({required this.summary});

  final MoodSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.isDark ? 0.14 : 0.22),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          summary.lines.join(' '),
          style: context.text.bodyMedium?.copyWith(height: 1.45),
        ),
      ),
    );
  }
}

/// How many days fell on each mood: face, label and count, so it reads
/// without relying on colour.
class _MoodMix extends StatelessWidget {
  const _MoodMix({required this.counts});

  final Map<Mood, int> counts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MOOD MIX', style: text.labelSmall?.copyWith(letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final m in Mood.scale)
              Expanded(
                child: Semantics(
                  label:
                      '${m.label}: ${counts[m] ?? 0} ${(counts[m] ?? 0) == 1 ? 'day' : 'days'}',
                  excludeSemantics: true,
                  child: Opacity(
                    opacity: (counts[m] ?? 0) == 0 ? 0.45 : 1,
                    child: Column(
                      children: [
                        MoodFace(mood: m, size: 30),
                        const SizedBox(height: 4),
                        Text(
                          '${counts[m] ?? 0}',
                          style: text.titleSmall?.copyWith(
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          m.label,
                          style: text.labelSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
