import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../authentication/cubit/auth_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../../mood_tracking/ui/widgets/day_index.dart';
import '../../shell/nav_cubit.dart';
import '../cubit/quote_cubit.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/quick_actions.dart';
import 'widgets/quote_card.dart';
import 'widgets/today_tiles.dart';
import 'widgets/week_strip.dart';

/// How much room there is for the dashboard, after the text size.
enum _Density {
  regular,

  /// Small phones: smaller parts, same content.
  compact,

  /// Small phones with large text: also without the quick actions, which
  /// repeat what the cards and the navigation bar already offer.
  tight;

  static _Density of(double height, double textScale) {
    final room = height / textScale;
    return room >= 640
        ? regular
        : room >= 470
        ? compact
        : tight;
  }
}

/// The dashboard. It fits the screen without scrolling: the quote card takes
/// the space the other parts leave.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _retry(BuildContext context) {
    context.read<JournalCubit>().load();
    context.read<MoodCubit>().load();
    context.read<QuoteCubit>().refreshIfExpired();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final journal = context.watch<JournalCubit>().state;
    final mood = context.watch<MoodCubit>().state;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    final loading =
        journal.status == LoadStatus.loading ||
        mood.status == LoadStatus.loading;
    final failed =
        journal.status == LoadStatus.error || mood.status == LoadStatus.error;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screen,
            10,
            AppSpacing.screen,
            // Always clear the nav bar, also on phones with tall system
            // navigation.
            math.max(
              AppSpacing.navClearance,
              MediaQuery.paddingOf(context).bottom + AppSpacing.navBarReserve,
            ),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620, maxHeight: 820),
              child: LayoutBuilder(
                builder: (context, box) {
                  final density = _Density.of(box.maxHeight, scale);
                  final gap = density == _Density.regular ? 14.0 : 10.0;
                  final header = _Header(user: user, density: density);

                  if (failed || loading) {
                    return Column(
                      children: [
                        header,
                        SizedBox(height: gap),
                        Expanded(
                          child: failed
                              ? SingleChildScrollView(
                                  child: ErrorState(
                                    onRetry: () => _retry(context),
                                  ),
                                )
                              : const HomeSkeleton(),
                        ),
                      ],
                    );
                  }

                  final compact = density != _Density.regular;
                  // Everything fits, so this doesn't scroll. Only very large
                  // text on a small phone needs more than the screen, and
                  // then scrolling beats cutting content off.
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            SizedBox(height: gap),
                            Expanded(
                              child: _enter(
                                _AtLeast(
                                  height: QuoteCard.minHeight(
                                    scale,
                                    compact: compact,
                                  ),
                                  child: QuoteCard(compact: compact),
                                ),
                                0,
                              ),
                            ),
                            SizedBox(height: gap),
                            if (density != _Density.tight) ...[
                              _enter(QuickActions(compact: compact), 1),
                              SizedBox(height: gap),
                            ],
                            _enter(
                              WeekStrip(
                                index: DayIndex(
                                  moods: mood.entries,
                                  journals: journal.entries,
                                ),
                                compact: compact,
                              ),
                              2,
                            ),
                            SizedBox(height: gap),
                            _enter(
                              TodayTiles(
                                today: mood.today,
                                journal: journal,
                                compact: compact,
                              ),
                              3,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _enter(Widget child, int index) {
  final delay = (70 * index).ms;
  return child
      .animate()
      .fadeIn(duration: 450.ms, delay: delay)
      .slideY(
        begin: 0.05,
        end: 0,
        duration: 450.ms,
        delay: delay,
        curve: Curves.easeOut,
      );
}

/// Tells the surrounding [IntrinsicHeight] that [child] needs only [height],
/// so a child that adapts to the space it gets can fill what is left.
class _AtLeast extends SingleChildRenderObjectWidget {
  const _AtLeast({required this.height, required super.child});

  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAtLeast(height);

  @override
  void updateRenderObject(BuildContext context, _RenderAtLeast renderObject) =>
      renderObject.height = height;
}

class _RenderAtLeast extends RenderProxyBox {
  _RenderAtLeast(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.density});

  final AppUser? user;
  final _Density density;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final now = DateTime.now();
    final regular = density == _Density.regular;
    final greeting = '${AppDates.greeting(now)},';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: (regular ? text.bodyLarge : text.bodySmall)?.copyWith(
                  color: p.textSecondary,
                  height: 1.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                user?.firstName ?? 'friend',
                style: regular ? text.displaySmall : text.headlineMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (density != _Density.tight) ...[
          const SizedBox(width: 10),
          Semantics(
            label: AppDates.fullDate(now),
            excludeSemantics: true,
            child: Text(
              '${AppDates.weekdayShort(now)}, ${AppDates.shortDate(now)}',
              style: text.bodySmall,
            ),
          ),
        ],
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => context.read<NavCubit>().goTo(NavCubit.profile),
          child: Semantics(
            button: true,
            label: 'Open profile',
            child: UserAvatar(
              initial: user?.initial ?? '?',
              size: regular ? 54 : 48,
            ),
          ),
        ),
      ],
    );
  }
}
