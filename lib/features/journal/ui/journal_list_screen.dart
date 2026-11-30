import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/journal_cubit.dart';
import 'journal_editor_screen.dart';
import 'widgets/entry_card.dart';
import 'widgets/filter_sheet.dart';

class JournalListScreen extends StatefulWidget {
  const JournalListScreen({super.key});

  @override
  State<JournalListScreen> createState() => _JournalListScreenState();
}

class _JournalListScreenState extends State<JournalListScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(JournalEntry entry) async {
    final cubit = context.read<JournalCubit>();
    final removed = await cubit.delete(entry.id);
    if (!mounted || removed == null) return;
    AppSnack.show(
      context,
      'Entry deleted',
      actionLabel: 'Undo',
      onAction: () => cubit.restore(removed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                BlocBuilder<JournalCubit, JournalState>(
                  builder: (context, s) {
                    final count = s.entries.length;
                    final active =
                        s.moodFilter != null ||
                        s.categoryFilter != null ||
                        !s.newestFirst;
                    return TabHeader(
                      title: 'Journal',
                      subtitle: s.status == LoadStatus.ready
                          ? '$count ${count == 1 ? 'entry' : 'entries'}'
                          : 'Your thoughts, safe here',
                      trailing: Stack(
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
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: context.palette.plum,
                                  border: Border.all(
                                    color: context.palette.surface,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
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
                const SizedBox(height: 4),
                Expanded(
                  child: _Body(
                    onDelete: _delete,
                    onClearFilters: () {
                      _search.clear();
                      cubit.clearFilters();
                    },
                  ),
                ),
              ],
            ),
            Positioned(
              right: AppSpacing.screen,
              bottom: AppSpacing.navClearance - 6,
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
          ],
        ),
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
                hintText: 'Search entries, tags, feelings',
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
        return SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TagChip(
                  label: 'All',
                  selected: s.categoryFilter == null,
                  onTap: () => cubit.setCategoryFilter(null),
                ),
              ),
              for (final c in AppContent.journalCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TagChip(
                    label: c,
                    selected: s.categoryFilter == c,
                    onTap: () => cubit.setCategoryFilter(
                      s.categoryFilter == c ? null : c,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.onDelete, required this.onClearFilters});

  final ValueChanged<JournalEntry> onDelete;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<JournalCubit, JournalState>(
      builder: (context, s) {
        if (s.status == LoadStatus.loading) {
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
        if (s.status == LoadStatus.error) {
          return ErrorState(onRetry: context.read<JournalCubit>().load);
        }

        final visible = s.visible;
        if (visible.isEmpty) {
          return s.hasFilters
              ? EmptyState(
                  kind: IllustrationKind.search,
                  title: 'Nothing matches',
                  message: 'Try a different word, or clear the filters to see everything.',
                  actionLabel: 'Clear filters',
                  actionIcon: Icons.filter_alt_off_rounded,
                  onAction: onClearFilters,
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

        // Entries grouped under month headings.
        final items = <Object>[];
        String? lastMonth;
        for (final e in visible) {
          final month = AppDates.monthYear(e.createdAt);
          if (month != lastMonth) {
            items.add(month);
            lastMonth = month;
          }
          items.add(e);
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            4,
            AppSpacing.screen,
            AppSpacing.navClearance + 56,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            if (item is String) {
              return Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 10, left: 4),
                child: Text(
                  item.toUpperCase(),
                  style: context.text.labelSmall?.copyWith(letterSpacing: 1.2),
                ),
              );
            }
            final entry = item as JournalEntry;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Dismissible(
                key: ValueKey(entry.id),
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
            ).animate().fadeIn(
              duration: 350.ms,
              delay: (40 * (i > 6 ? 6 : i)).ms,
            );
          },
        );
      },
    );
  }
}
