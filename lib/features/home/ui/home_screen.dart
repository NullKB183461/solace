import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../authentication/cubit/auth_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../journal/ui/journal_editor_screen.dart';
import '../../journal/ui/widgets/entry_card.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../../shell/nav_cubit.dart';
import '../cubit/quote_cubit.dart';
import 'widgets/daily_progress_card.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/mood_summary_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Pull-to-refresh reloads entries; the quote only changes once its
  /// 24-hour cycle has ended.
  Future<void> _refresh(BuildContext context) => Future.wait([
    context.read<JournalCubit>().load(),
    context.read<MoodCubit>().load(),
    context.read<QuoteCubit>().refreshIfExpired(),
  ]);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = context.select((AuthCubit c) => c.state.user);
    final journal = context.watch<JournalCubit>().state;
    final mood = context.watch<MoodCubit>().state;

    final loading =
        journal.status == LoadStatus.loading ||
        mood.status == LoadStatus.loading;
    final failed =
        journal.status == LoadStatus.error || mood.status == LoadStatus.error;

    Widget body;
    if (failed) {
      body = SizedBox(
        height: 420,
        child: ErrorState(onRetry: () => _refresh(context)),
      );
    } else if (loading) {
      body = const HomeSkeleton();
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _enter(const _ReflectionCard(), 0),
          const SizedBox(height: 16),
          _enter(const _QuickActions(), 1),
          const SizedBox(height: 16),
          _enter(DailyProgressCard(journal: journal), 2),
          const SizedBox(height: 16),
          _enter(MoodSummaryCard(mood: mood), 3),
          const SizedBox(height: 24),
          _enter(_RecentEntries(entries: journal.entries), 4),
          const SizedBox(height: 16),
          _enter(const _CompanionCard(), 5),
        ],
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: p.primary,
          backgroundColor: p.surface,
          onRefresh: () => _refresh(context),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              14,
              AppSpacing.screen,
              AppSpacing.navClearance + 12,
            ),
            children: [
              _Header(user: user),
              const SizedBox(height: 20),
              body,
            ],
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

class _Header extends StatelessWidget {
  const _Header({required this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final now = DateTime.now();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppDates.greeting(now)},',
                style: text.bodyLarge?.copyWith(color: p.textSecondary),
              ),
              Text(user?.firstName ?? 'friend', style: text.displaySmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: p.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(AppDates.fullDate(now), style: text.bodySmall),
                ],
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => context.read<NavCubit>().goTo(NavCubit.profile),
          child: Semantics(
            button: true,
            label: 'Open profile',
            child: UserAvatar(initial: user?.initial ?? '?', size: 54),
          ),
        ),
      ],
    );
  }
}

/// Daily Reflection Quote (API Ninjas via the backend). The same quote stays
/// for its whole 24-hour cycle; offline it shows the saved quote.
class _ReflectionCard extends StatelessWidget {
  const _ReflectionCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final quoteState = context.watch<QuoteCubit>().state;
    final quote = quoteState.quote;
    final loading = quote == null && quoteState.status == LoadStatus.loading;

    String? note;
    if (quote?.origin == QuoteOrigin.stale) {
      note = "You're offline, so this is your last saved quote.";
    } else if (quote?.origin == QuoteOrigin.fallback ||
        (quote == null && quoteState.status == LoadStatus.error)) {
      note = "Couldn't load today's quote, so here's one to sit with.";
    }

    final text = quote?.quote ?? AppContent.quotes.first;
    final prompt = quote == null
        ? AppContent.reflectionPrompts.first
        : 'Reflecting on "${quote.quote}"${quote.hasAuthor ? ' (${quote.author})' : ''}';

    return SoftCard(
      padding: const EdgeInsets.all(20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          p.accent.withValues(alpha: p.isDark ? 0.35 : 0.45),
          p.moonGlow.withValues(alpha: p.isDark ? 0.10 : 0.55),
        ],
      ),
      child: Stack(
        children: [
          // Decorative only: painted first, so it sits behind the text.
          Positioned(
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: const SoftIllustration(
                  kind: IllustrationKind.moonCloud,
                  size: 92,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.nightlight_round, size: 16, color: p.plum),
                  const SizedBox(width: 6),
                  Text(
                    "TODAY'S REFLECTION",
                    style: context.text.labelSmall?.copyWith(
                      color: p.plum,
                      letterSpacing: 1.3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(right: 40),
                child: loading
                    ? const _QuoteSkeleton()
                    : AnimatedSwitcher(
                        duration: AppMotion.medium,
                        child: Column(
                          key: ValueKey(text),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '“$text”',
                              style: context.text.headlineSmall?.copyWith(
                                fontStyle: FontStyle.italic,
                                height: 1.25,
                                // Dark mode: a soft dark halo keeps the light
                                // text legible over the moon and sparkles.
                                shadows: p.isDark
                                    ? [
                                        // Tight outline + soft halo so cream
                                        // text stays readable over the moon.
                                        Shadow(
                                          color: p.skyTop.withValues(
                                            alpha: 0.95,
                                          ),
                                          blurRadius: 3,
                                        ),
                                        Shadow(
                                          color: p.skyTop.withValues(
                                            alpha: 0.85,
                                          ),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                            if (quote?.hasAuthor ?? false) ...[
                              const SizedBox(height: 10),
                              Text(
                                '— ${quote!.author}',
                                style: context.text.bodyMedium?.copyWith(
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                            if (note != null) ...[
                              const SizedBox(height: 8),
                              Text(note, style: context.text.bodySmall),
                            ],
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 18),
              AppButton(
                label: 'Write about this',
                icon: Icons.edit_rounded,
                compact: true,
                expand: false,
                onPressed: loading
                    ? null
                    : () => AppRouter.push(
                        context,
                        JournalEditorScreen(prompt: prompt),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuoteSkeleton extends StatelessWidget {
  const _QuoteSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget line(double widthFactor) => FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 16,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: p.textSecondary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
    return Semantics(
      label: "Loading today's quote",
      child: Shimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [line(1), line(0.85), line(0.4)],
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final nav = context.read<NavCubit>();
    return Row(
      children: [
        Expanded(
          child: _QuickAction(
            icon: Icons.edit_note_rounded,
            label: 'New entry',
            onTap: () => AppRouter.push(context, const JournalEditorScreen()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickAction(
            icon: Icons.mood_rounded,
            label: 'Log mood',
            onTap: () => nav.goTo(NavCubit.mood),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickAction(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'Talk',
            onTap: () => nav.goTo(NavCubit.companion),
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SoftCard(
      onTap: onTap,
      raised: true,
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.primary.withValues(alpha: 0.14),
            ),
            child: Icon(icon, color: p.accentText, size: 24),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: context.text.labelMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _RecentEntries extends StatelessWidget {
  const _RecentEntries({required this.entries});

  /// Newest first (as kept by JournalCubit).
  final List<JournalEntry> entries;

  static const _limit = 5;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Recent entries',
          actionLabel: entries.isEmpty ? null : 'See all',
          onAction: () => context.read<NavCubit>().goTo(NavCubit.journal),
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          SoftCard(
            muted: true,
            child: Column(
              children: [
                Text(
                  'Your entries will appear here.',
                  style: context.text.bodyMedium?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                AppButton(
                  label: 'Write your first entry',
                  icon: Icons.edit_rounded,
                  compact: true,
                  expand: false,
                  onPressed: () =>
                      AppRouter.push(context, const JournalEditorScreen()),
                ),
              ],
            ),
          )
        else
          for (final e in entries.take(_limit))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: EntryCard(entry: e),
            ),
      ],
    );
  }
}

class _CompanionCard extends StatelessWidget {
  const _CompanionCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return SoftCard(
      onTap: () => context.read<NavCubit>().goTo(NavCubit.companion),
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          p.plum.withValues(alpha: p.isDark ? 0.35 : 0.14),
          p.accent.withValues(alpha: 0.32),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Need someone to talk to?', style: text.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Alex, your AI companion, is here to listen.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 14),
                AppButton(
                  label: 'Talk to Alex',
                  icon: Icons.chat_bubble_rounded,
                  compact: true,
                  expand: false,
                  variant: AppButtonVariant.soft,
                  onPressed: () =>
                      context.read<NavCubit>().goTo(NavCubit.companion),
                ),
              ],
            ),
          ),
          const SoftIllustration(kind: IllustrationKind.chat, size: 104),
        ],
      ),
    );
  }
}
