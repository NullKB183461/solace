import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../cubit/mood_cubit.dart';
import '../cubit/mood_stats.dart';
import 'sections/mood_calendar_screen.dart';
import 'sections/mood_history_screen.dart';
import 'sections/mood_insights_screen.dart';
import 'sections/mood_today_screen.dart';
import 'widgets/day_index.dart';
import 'widgets/mood_previews.dart';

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
    final now = DateTime.now();
    final today = mood.today;
    final index = DayIndex(moods: mood.entries, journals: journal.entries);

    var loggedDays = 0;
    for (var d = 1; d <= now.day; d++) {
      if (index.hasActivity(DateTime(now.year, now.month, d))) loggedDays++;
    }
    final days = '$loggedDays ${loggedDays == 1 ? 'day' : 'days'}';
    final recent = index.recentDays(3);

    // The last 30 days, as on the Insights page.
    final start = AppDates.dateOnly(now).subtract(const Duration(days: 29));
    final logs = mood.stats.between(start, start.add(const Duration(days: 30)));
    final counts = mood.stats.distribution(logs);
    final most = counts.values.fold(0, math.max);
    final common = [
      for (final m in Mood.scale)
        if (counts[m] == most) m,
    ];
    final insight = switch (common) {
      _ when logs.isEmpty => 'Check in to see patterns',
      // Too little to call it "mostly" anything.
      _ when logs.length < MoodSummary.minDaysForTrend => 'Just getting started',
      [final only] => 'Mostly ${only.label.toLowerCase()}',
      _ => 'A mix of moods',
    };

    return [
      _Option(
        title: 'Today',
        headline: today == null
            ? 'How are you feeling?'
            : 'Feeling ${today.mood.label.toLowerCase()}',
        caption: mood.status == LoadStatus.error && today == null
            ? "Couldn't load today's check-in. Open to try again."
            : today == null
            ? 'Check in with one tap'
            : 'Checked in at ${AppDates.time(today.date)}',
        summary: today == null
            ? 'How are you feeling?'
            : 'Feeling ${today.mood.label.toLowerCase()}, '
                  'at ${AppDates.time(today.date)}',
        page: const MoodTodayScreen(),
      ),
      _Option(
        title: 'Calendar',
        headline: AppDates.monthShort(now),
        caption: loggedDays == 0 ? 'Your days fill in here' : '$days so far',
        summary: '$days in ${AppDates.month(now)}',
        preview: MonthDots(index: index, today: now),
        page: const MoodCalendarScreen(),
      ),
      _Option(
        title: 'Insights',
        headline: '30 days',
        caption: insight,
        summary: logs.isEmpty ? insight : '$insight, last 30 days',
        preview: MoodBars(counts: counts),
        page: const MoodInsightsScreen(),
      ),
      _Option(
        title: 'History',
        caption: _latest(recent, now),
        summary: _latest(recent, now),
        page: const MoodHistoryScreen(),
      ),
    ];
  }

  /// "Today, yesterday, Sunday": the latest recorded days, by name within
  /// the last week, else by date.
  static String _latest(List<DateTime> days, DateTime now) {
    if (days.isEmpty) return 'Nothing yet';
    final today = AppDates.dateOnly(now);
    final names = [
      for (final d in days)
        switch (today.difference(d).inDays) {
          0 => 'today',
          1 => 'yesterday',
          < 7 => AppDates.weekday(d),
          _ => AppDates.shortDate(d),
        },
    ];
    final text = names.join(', ');
    return text[0].toUpperCase() + text.substring(1);
  }
}

class _Option {
  const _Option({
    required this.title,
    required this.caption,
    required this.summary,
    required this.page,
    this.headline = '',
    this.preview,
  });

  final String title;

  /// Today: the large line. Calendar and Insights: the period, top right.
  final String headline;
  final String caption;

  /// What it says right now in one line, for plain rows and screen readers.
  final String summary;

  /// A miniature of the page, drawn from the user's own days.
  final Widget? preview;
  final Widget page;
}

/// Lays the options out: Today large, Calendar and Insights side by side,
/// History below. Cards grow with the screen only up to a point, so a tall
/// phone shows sky rather than empty cards. On short screens or with large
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
        // The least each part needs at this text size.
        final hero = 28 + 98 * scale;
        final tiles = 46 + 122 * scale;
        final history = 54 * scale;
        final spare = box.maxHeight - hero - tiles - history - 2 * _gap;

        if (scale > 1.3 || spare < 0) {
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
            SizedBox(
              height: math.min(200, hero + spare * 0.35),
              child: _OptionCard(
                option: options[0],
                highlighted: true,
                child: _TodayContent(option: options[0], mood: today),
              ),
            ),
            const SizedBox(height: _gap),
            SizedBox(
              // A month of dots needs no more than this at any width.
              height: math.min(math.max(222, tiles), tiles + spare * 0.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
            SizedBox(
              height: math.min(76, history + spare * 0.15),
              child: _OptionCard(
                option: options[3],
                child: _LineContent(option: options[3]),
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
                      option.headline,
                      style: text.headlineSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.caption,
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

/// Name and period, the miniature, and what it adds up to.
class _TileContent extends StatelessWidget {
  const _TileContent({required this.option});

  final _Option option;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _OneLine(option.title, style: text.titleMedium)),
              const SizedBox(width: 8),
              Text(option.headline, style: text.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(child: option.preview ?? const SizedBox.shrink()),
          const SizedBox(height: 8),
          _OneLine(option.caption, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// Name on the left, its latest days on the right.
class _LineContent extends StatelessWidget {
  const _LineContent({required this.option});

  final _Option option;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text(option.title, style: text.titleMedium),
          const SizedBox(width: 16),
          Expanded(
            child: _OneLine(
              option.caption,
              style: text.bodySmall,
              alignment: Alignment.centerRight,
            ),
          ),
        ],
      ),
    );
  }
}

/// Short screens and large text: the name, and what it says if it fits.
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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          final showSummary =
              box.maxHeight >= line(text.titleMedium) + line(text.bodySmall) + 4;
          return Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shrinks a little rather than clipping when space is
                    // really tight.
                    Flexible(
                      child: _OneLine(option.title, style: text.titleMedium),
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

/// A single line that shrinks to fit instead of wrapping or clipping.
class _OneLine extends StatelessWidget {
  const _OneLine(
    this.text, {
    this.style,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle? style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, style: style, softWrap: false),
  );
}
