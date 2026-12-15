import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../cubit/mood_cubit.dart';
import 'sections/mood_calendar_screen.dart';
import 'sections/mood_history_screen.dart';
import 'sections/mood_insights_screen.dart';
import 'sections/mood_today_screen.dart';
import 'widgets/day_index.dart';
import 'widgets/mood_day_label.dart';

/// The Mood tab: a hub that always fits the screen. Each option shows a
/// one-line live summary and opens its own page (Today, Calendar, Insights,
/// History).
class MoodScreen extends StatelessWidget {
  const MoodScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mood = context.watch<MoodCubit>().state;
    final journal = context.watch<JournalCubit>().state;
    final options = _options(context, mood, journal);
    // Very large text on a short screen: the options matter more than the
    // subtitle.
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final showSubtitle = MediaQuery.sizeOf(context).height >= 450 * scale;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TabHeader(
              title: 'Mood',
              subtitle: showSubtitle ? 'However you feel is welcome here' : null,
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  4,
                  AppSpacing.screen,
                  // Nothing scrolls here, so always clear the nav bar, also
                  // on phones with tall system navigation.
                  math.max(
                    AppSpacing.navClearance,
                    MediaQuery.paddingOf(context).bottom +
                        AppSpacing.navBarReserve,
                  ),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 620,
                      maxHeight: 700,
                    ),
                    child: _Hub(options: options, today: mood.today?.mood),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_Option> _options(
    BuildContext context,
    MoodState mood,
    JournalState journal,
  ) {
    final p = context.palette;
    final now = DateTime.now();
    final today = mood.today;
    final index = DayIndex(moods: mood.entries, journals: journal.entries);

    var loggedDays = 0;
    for (var d = 1; d <= now.day; d++) {
      if (index.hasActivity(DateTime(now.year, now.month, d))) loggedDays++;
    }
    final weekStart = AppDates.startOfWeek(now);
    final average = mood.stats.average(
      mood.stats.between(weekStart, weekStart.add(const Duration(days: 7))),
    );
    final recent = index.recentDays(1);

    return [
      _Option(
        title: today == null
            ? 'How are you feeling?'
            : 'Feeling ${today.mood.label.toLowerCase()}',
        summary: mood.status == LoadStatus.error && today == null
            ? "Couldn't load today's check-in. Open to try again."
            : today == null
            ? 'Check in with one tap'
            : 'Checked in at ${AppDates.time(today.date)}',
        icon: Icons.mood_rounded,
        tint: p.primary,
        page: const MoodTodayScreen(),
      ),
      _Option(
        title: 'Calendar',
        summary: loggedDays == 0
            ? 'Your days at a glance'
            : '$loggedDays ${loggedDays == 1 ? 'day' : 'days'} this month',
        icon: Icons.calendar_month_rounded,
        tint: p.accent,
        page: const MoodCalendarScreen(),
      ),
      _Option(
        title: 'Insights',
        summary: average == null
            ? 'Patterns in your week'
            : 'Week average: ${Mood.fromScore(average).label}',
        icon: Icons.insights_rounded,
        tint: p.gold,
        page: const MoodInsightsScreen(),
      ),
      _Option(
        title: 'History',
        summary: recent.isEmpty
            ? 'Look back on your recent days'
            : 'Latest: ${moodDayLabel(recent.first)}',
        icon: Icons.history_rounded,
        tint: p.plum,
        page: const MoodHistoryScreen(),
      ),
    ];
  }
}

class _Option {
  const _Option({
    required this.title,
    required this.summary,
    required this.icon,
    required this.tint,
    required this.page,
  });

  final String title;
  final String summary;
  final IconData icon;
  final Color tint;
  final Widget page;
}

/// Lays the options out in the space there is: Today large, Calendar and
/// Insights side by side, History below. On short screens or with large
/// text they become equal rows, so nothing overflows or needs scrolling.
class _Hub extends StatelessWidget {
  const _Hub({required this.options, required this.today});

  /// Today, Calendar, Insights, History.
  final List<_Option> options;
  final Mood? today;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = scale <= 1.3 && box.maxHeight >= 190 + 200 * scale;
        if (!roomy) {
          return Column(
            children: [
              for (final (i, o) in options.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Expanded(
                  child: _OptionCard(option: o, child: _RowContent(option: o)),
                ),
              ],
            ],
          );
        }
        return Column(
          children: [
            Expanded(
              flex: 10,
              child: _OptionCard(
                option: options[0],
                highlighted: true,
                child: _TodayContent(option: options[0], mood: today),
              ),
            ),
            const SizedBox(height: _gap),
            Expanded(
              flex: 10,
              child: Row(
                children: [
                  for (final (i, o) in options.sublist(1, 3).indexed) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: _OptionCard(
                        option: o,
                        child: _TileContent(option: o),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: _gap),
            Expanded(
              flex: 5,
              child: _OptionCard(
                option: options[3],
                child: _RowContent(option: options[3]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The tappable surface shared by every option.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.option,
    required this.child,
    this.highlighted = false,
  });

  final _Option option;
  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    void open() {
      Haptics.light();
      AppRouter.push(context, option.page);
    }

    return Semantics(
      button: true,
      label: '${option.title}. ${option.summary}',
      excludeSemantics: true,
      onTap: open,
      child: SoftCard(
        onTap: open,
        padding: EdgeInsets.zero,
        gradient: highlighted
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  p.accent.withValues(alpha: p.isDark ? 0.35 : 0.45),
                  p.moonGlow.withValues(alpha: p.isDark ? 0.10 : 0.55),
                ],
              )
            : null,
        child: SizedBox.expand(child: child),
      ),
    );
  }
}

class _TodayContent extends StatelessWidget {
  const _TodayContent({required this.option, required this.mood});

  final _Option option;
  final Mood? mood;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      child: LayoutBuilder(
        builder: (context, box) {
          final art = math.min(110.0, box.maxHeight * 0.8);
          return Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TODAY',
                      style: text.labelSmall?.copyWith(
                        color: p.plum,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      option.title,
                      style: text.headlineSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.summary,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              mood == null
                  ? SoftIllustration(
                      kind: IllustrationKind.moods,
                      size: art,
                      floating: false,
                    )
                  : MoodFace(mood: mood!, size: art * 0.8),
            ],
          );
        },
      ),
    );
  }
}

class _TileContent extends StatelessWidget {
  const _TileContent({required this.option});

  final _Option option;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Badge(option: option, size: 44),
          const Spacer(),
          Text(
            option.title,
            style: text.titleLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            option.summary,
            style: text.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _RowContent extends StatelessWidget {
  const _RowContent({required this.option});

  final _Option option;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle? s) =>
        scaler.scale(s?.fontSize ?? 14) * (s?.height ?? 1.4);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          // The summary is a nicety: drop it before anything gets clipped.
          final showSummary =
              box.maxHeight >= line(text.titleMedium) + line(text.bodySmall) + 4;
          return Row(
            children: [
              _Badge(option: option, size: math.min(44, box.maxHeight)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shrinks a little rather than clipping when space is
                    // really tight.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(option.title, style: text.titleMedium),
                      ),
                    ),
                    if (showSummary)
                      Text(
                        option.summary,
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textSecondary),
            ],
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.option, required this.size});

  final _Option option;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: option.tint.withValues(alpha: p.isDark ? 0.22 : 0.28),
      ),
      child: Icon(option.icon, size: size * 0.52, color: p.textPrimary),
    );
  }
}
