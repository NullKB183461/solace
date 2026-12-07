import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/journal_cubit.dart';
import 'journal_actions.dart';
import 'journal_editor_screen.dart';
import 'widgets/entry_card.dart';
import 'widgets/filter_sheet.dart';

/// Search, filters and sort live in [JournalCubit], so they (and the list's
/// scroll position) are still there after opening an entry and coming back.
class JournalListScreen extends StatefulWidget {
  const JournalListScreen({super.key});

  @override
  State<JournalListScreen> createState() => _JournalListScreenState();
}

class _JournalListScreenState extends State<JournalListScreen> {
  late final TextEditingController _search = TextEditingController(
    text: context.read<JournalCubit>().state.query,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// How often each entry was swiped away. Part of its row's key, so if a
  /// delete fails (or is undone) the entry returns as a fresh row instead
  /// of the one that was dismissed.
  final Map<String, int> _swipes = {};

  Future<void> _delete(JournalEntry entry) {
    setState(() => _swipes.update(entry.id, (n) => n + 1, ifAbsent: () => 1));
    return deleteJournalEntry(context, entry);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    return BlocListener<JournalCubit, JournalState>(
      // Keep the search box in step when the query is cleared elsewhere
      // (Reset all, sign-out).
      listenWhen: (a, b) => a.query != b.query && b.query != _search.text,
      listener: (context, s) => _search.text = s.query,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  BlocBuilder<JournalCubit, JournalState>(
                    buildWhen: (a, b) =>
                        a.status != b.status ||
                        a.entries.length != b.entries.length ||
                        a.hasAdjustments != b.hasAdjustments,
                    builder: (context, s) {
                      final count = s.entries.length;
                      return TabHeader(
                        title: 'Journal',
                        subtitle: s.status == LoadStatus.ready
                            ? '$count ${count == 1 ? 'entry' : 'entries'}'
                            : 'Your thoughts, safe here',
                        trailing: _FilterButton(active: s.hasAdjustments),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screen,
                    ),
                    child: _SearchField(
                      controller: _search,
                      onChanged: cubit.setQuery,
                      onClear: () {
                        _search.clear();
                        cubit.setQuery('');
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  const _CategoryStrip(),
                  const _ActiveFilters(),
                  const SizedBox(height: 4),
                  Expanded(
                    child: _Body(swipes: _swipes, onDelete: _delete),
                  ),
                ],
              ),
              const Positioned(
                right: AppSpacing.screen,
                bottom: AppSpacing.navClearance - 6,
                child: _WriteButton(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating Write button, shown once the journal has something in it. An
/// empty journal has "Write your first entry" instead, so there is only
/// ever one way in on screen.
class _WriteButton extends StatelessWidget {
  const _WriteButton();

  @override
  Widget build(BuildContext context) {
    final show = context.select((JournalCubit c) => c.state.journalStarted);
    return AnimatedSwitcher(
      duration: AppMotion.medium,
      switchInCurve: AppMotion.smooth,
      switchOutCurve: AppMotion.smooth,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: !show
          ? const SizedBox.shrink(key: ValueKey('no-write-button'))
          : KeyedSubtree(
              key: const ValueKey('write-button'),
              child:
                  AppButton(
                        label: 'Write',
                        icon: Icons.edit_rounded,
                        expand: false,
                        onPressed: () => AppRouter.push(
                          context,
                          const JournalEditorScreen(),
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 400.ms)
                      .scale(begin: const Offset(0.9, 0.9)),
            ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: active ? 'Filters on' : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          RoundIconButton(
            icon: Icons.tune_rounded,
            tooltip: 'Filter and sort',
            onTap: () => showSoftSheet<void>(
              context,
              builder: (_) => const JournalFilterSheet(),
            ),
          ),
          if (active)
            Positioned(
              top: 2,
              right: 2,
              child: IgnorePointer(
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.plum,
                    border: Border.all(color: p.surface, width: 2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: p.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 22, color: p.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: context.text.bodyLarge,
              cursorColor: p.primary,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Search words, moods or #tags',
                hintStyle: context.text.bodyMedium?.copyWith(
                  color: p.textSecondary.withValues(alpha: 0.6),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 4)
                : IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: p.textSecondary,
                    ),
                    onPressed: onClear,
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    return BlocBuilder<JournalCubit, JournalState>(
      buildWhen: (a, b) => a.categoryFilter != b.categoryFilter,
      builder: (context, s) {
        Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            selected: selected,
            button: true,
            label: label == 'All' ? 'All categories' : 'Category $label',
            excludeSemantics: true,
            onTap: onTap,
            child: TagChip(label: label, selected: selected, onTap: onTap),
          ),
        );
        return SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            children: [
              chip(
                'All',
                s.categoryFilter == null,
                () => cubit.setCategoryFilter(null),
              ),
              for (final c in AppContent.journalCategories)
                chip(
                  c,
                  s.categoryFilter == c,
                  () =>
                      cubit.setCategoryFilter(s.categoryFilter == c ? null : c),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Filters that are not visible elsewhere on screen (mood, tag, dates,
/// sort), each removable on its own, plus "Clear all".
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    return BlocBuilder<JournalCubit, JournalState>(
      buildWhen: (a, b) =>
          a.moodFilter != b.moodFilter ||
          a.tagFilter != b.tagFilter ||
          a.dateRange != b.dateRange ||
          a.newestFirst != b.newestFirst ||
          a.hasFilters != b.hasFilters,
      builder: (context, s) {
        final chips = <Widget>[
          if (s.moodFilter != null)
            _RemovableChip(
              label: s.moodFilter!.label,
              semantics: 'Mood ${s.moodFilter!.label}',
              leading: MoodFace(mood: s.moodFilter!, size: 18),
              onRemove: () => cubit.setMoodFilter(null),
            ),
          if (s.tagFilter != null)
            _RemovableChip(
              label: '#${s.tagFilter}',
              semantics: 'Tag ${s.tagFilter}',
              onRemove: () => cubit.setTagFilter(null),
            ),
          if (s.dateRange != null)
            _RemovableChip(
              label: s.dateRange!.label,
              semantics: 'Dates ${s.dateRange!.label}',
              icon: Icons.date_range_rounded,
              onRemove: () => cubit.setDateRange(null),
            ),
          if (!s.newestFirst)
            _RemovableChip(
              label: 'Oldest first',
              semantics: 'Sorted oldest first',
              icon: Icons.arrow_upward_rounded,
              onRemove: () => cubit.setNewestFirst(true),
            ),
        ];
        final show = chips.isNotEmpty || s.hasFilters;
        return AnimatedSize(
          duration: AppMotion.fast,
          curve: AppMotion.smooth,
          alignment: Alignment.topCenter,
          child: !show
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen,
                      ),
                      children: [
                        for (final c in chips)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: c,
                          ),
                        Center(
                          child: AppButton(
                            label: 'Clear all',
                            variant: AppButtonVariant.ghost,
                            compact: true,
                            expand: false,
                            onPressed: cubit.clearFilters,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({
    required this.label,
    required this.semantics,
    required this.onRemove,
    this.icon,
    this.leading,
  });

  final String label;
  final String semantics;
  final VoidCallback onRemove;
  final IconData? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: '$semantics. Remove filter',
      excludeSemantics: true,
      onTap: onRemove,
      child: PressableScale(
        onTap: onRemove,
        scale: 0.95,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: p.primary, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null)
                leading!
              else if (icon != null)
                Icon(icon, size: 15, color: p.accentText),
              if (leading != null || icon != null) const SizedBox(width: 6),
              Text(
                label,
                style: context.text.labelMedium?.copyWith(color: p.accentText),
              ),
              const SizedBox(width: 4),
              Icon(Icons.close_rounded, size: 16, color: p.accentText),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.swipes, required this.onDelete});

  final Map<String, int> swipes;
  final ValueChanged<JournalEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return BlocBuilder<JournalCubit, JournalState>(
      builder: (context, s) {
        if (s.status == LoadStatus.loading && s.entries.isEmpty) {
          return const SingleChildScrollView(
            physics: NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen + 4,
              8,
              AppSpacing.screen + 4,
              0,
            ),
            child: EntryListSkeleton(count: 4),
          );
        }
        if (s.status == LoadStatus.error && s.entries.isEmpty) {
          return ErrorState(onRetry: context.read<JournalCubit>().load);
        }

        // Drafts for entries that still exist (or new entries).
        final ids = {for (final e in s.entries) e.id};
        final drafts = s.hasFilters
            ? const <JournalDraft>[]
            : s.drafts
                  .where((d) => d.isNewEntry || ids.contains(d.key))
                  .toList();

        final visible = s.visible;
        if (visible.isEmpty && drafts.isEmpty) {
          return s.hasFilters
              ? EmptyState(
                  kind: IllustrationKind.search,
                  title: 'Nothing matches',
                  message: 'Try a different word, or clear the filters to see everything.',
                  actionLabel: 'Clear filters',
                  actionIcon: Icons.filter_alt_off_rounded,
                  onAction: context.read<JournalCubit>().clearFilters,
                )
              : EmptyState(
                  kind: IllustrationKind.notebook,
                  title: 'Your journal is waiting',
                  message: 'Write a few lines about your day. There is no right or wrong way to begin.',
                  actionLabel: 'Write your first entry',
                  actionIcon: Icons.edit_rounded,
                  onAction: () =>
                      AppRouter.push(context, const JournalEditorScreen()),
                );
        }

        // Drafts first, then entries grouped under month headings.
        final items = <Object>[];
        if (drafts.isNotEmpty) {
          items.add('Unfinished drafts');
          items.addAll(drafts);
        }
        String? lastMonth;
        for (final e in visible) {
          final month = AppDates.monthYear(e.createdAt);
          if (month != lastMonth) {
            items.add(month);
            lastMonth = month;
          }
          items.add(e);
        }
        if (s.hasFilters) {
          items.insert(0, _ResultCount(visible.length));
        }

        return ListView.builder(
          // Remembers the scroll position while an entry is open.
          key: const PageStorageKey('journal-entries'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            4,
            AppSpacing.screen,
            AppSpacing.navClearance + 56,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            if (item is _ResultCount) {
              return Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    item.count == 1
                        ? '1 entry found'
                        : '${item.count} entries found',
                    style: context.text.bodySmall,
                  ),
                ),
              );
            }
            if (item is String) {
              return Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 10, left: 4),
                child: Semantics(
                  header: true,
                  child: Text(
                    item.toUpperCase(),
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              );
            }
            if (item is JournalDraft) {
              JournalEntry? original;
              for (final e in s.entries) {
                if (e.id == item.key) original = e;
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DraftCard(
                  draft: item,
                  onTap: () => AppRouter.push(
                    context,
                    JournalEditorScreen(entry: original),
                  ),
                ),
              );
            }
            final entry = item as JournalEntry;
            final card = Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Dismissible(
                key: ValueKey((entry.id, swipes[entry.id] ?? 0)),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => onDelete(entry),
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  decoration: BoxDecoration(
                    color: p.danger.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Icon(Icons.delete_outline_rounded, color: p.danger),
                ),
                child: EntryCard(entry: entry),
              ),
            );
            if (reduceMotion) return card;
            return card.animate().fadeIn(
              duration: 350.ms,
              delay: (40 * (i > 6 ? 6 : i)).ms,
            );
          },
        );
      },
    );
  }
}

class _ResultCount {
  const _ResultCount(this.count);
  final int count;
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.draft, required this.onTap});

  final JournalDraft draft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final hidePreview = context.select(
      (SettingsCubit c) => c.state.hidePreviews,
    );
    final when =
        '${AppDates.relativeDay(draft.savedAt)}, ${AppDates.time(draft.savedAt)}';
    final kind = draft.isNewEntry ? 'Draft' : 'Unsaved changes';
    final preview = draft.content.trim();

    return Semantics(
      button: true,
      label: '$kind: ${draft.displayTitle}. Kept on this device $when.',
      hint: 'Continue writing',
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        muted: true,
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.edit_note_rounded, color: p.plum),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    draft.displayTitle,
                    style: text.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$kind · kept on this device $when',
                    style: text.bodySmall,
                  ),
                  if (!hidePreview && preview.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}
