import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/journal_cubit.dart';

/// Mood, category, tag, date and sort-order filters for the journal list.
/// Changes apply immediately; the list behind updates as you choose.
class JournalFilterSheet extends StatelessWidget {
  const JournalFilterSheet({super.key});

  Future<void> _pickRange(BuildContext context, JournalState s) async {
    final cubit = context.read<JournalCubit>();
    final now = DateTime.now();
    final current = s.dateRange;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: current == null
          ? null
          : DateTimeRange(start: current.start, end: current.last),
      helpText: 'Show entries between',
    );
    if (picked == null) return;
    cubit.setDateRange(JournalDateRange.days(picked.start, picked.end));
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    final text = context.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: BlocBuilder<JournalCubit, JournalState>(
        builder: (context, s) {
          final tags = s.usedTags;
          final range = s.dateRange;
          bool isPreset(int days) => range?.presetDays == days;
          final custom = range != null && range.presetDays == null;

          Widget choice(
            String label, {
            required bool selected,
            required VoidCallback onTap,
            IconData? icon,
            Widget? leading,
          }) => Semantics(
            selected: selected,
            button: true,
            label: label,
            excludeSemantics: true,
            onTap: onTap,
            child: TagChip(
              label: label,
              selected: selected,
              icon: icon,
              leading: leading,
              onTap: onTap,
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter & sort', style: text.headlineSmall),
              const SizedBox(height: 20),
              Text('Mood', style: text.labelMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  choice(
                    'Any mood',
                    selected: s.moodFilter == null,
                    onTap: () => cubit.setMoodFilter(null),
                  ),
                  for (final mood in Mood.scale)
                    choice(
                      mood.label,
                      selected: s.moodFilter == mood,
                      leading: MoodFace(mood: mood, size: 20),
                      onTap: () => cubit.setMoodFilter(
                        s.moodFilter == mood ? null : mood,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Category', style: text.labelMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  choice(
                    'All',
                    selected: s.categoryFilter == null,
                    onTap: () => cubit.setCategoryFilter(null),
                  ),
                  for (final c in AppContent.journalCategories)
                    choice(
                      c,
                      selected: s.categoryFilter == c,
                      onTap: () => cubit.setCategoryFilter(
                        s.categoryFilter == c ? null : c,
                      ),
                    ),
                ],
              ),
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Tag', style: text.labelMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    choice(
                      'Any tag',
                      selected: s.tagFilter == null,
                      onTap: () => cubit.setTagFilter(null),
                    ),
                    for (final t in tags.take(12))
                      choice(
                        '#$t',
                        selected: s.tagFilter == t,
                        onTap: () =>
                            cubit.setTagFilter(s.tagFilter == t ? null : t),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text('Date', style: text.labelMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  choice(
                    'Any time',
                    selected: range == null,
                    onTap: () => cubit.setDateRange(null),
                  ),
                  choice(
                    'Last 7 days',
                    selected: isPreset(7),
                    onTap: () => cubit.setDateRange(
                      isPreset(7) ? null : JournalDateRange.lastDays(7),
                    ),
                  ),
                  choice(
                    'Last 30 days',
                    selected: isPreset(30),
                    onTap: () => cubit.setDateRange(
                      isPreset(30) ? null : JournalDateRange.lastDays(30),
                    ),
                  ),
                  choice(
                    custom ? range.label : 'Pick dates…',
                    icon: Icons.date_range_rounded,
                    selected: custom,
                    onTap: () => _pickRange(context, s),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Sort by', style: text.labelMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  choice(
                    'Newest first',
                    icon: Icons.arrow_downward_rounded,
                    selected: s.newestFirst,
                    onTap: () => cubit.setNewestFirst(true),
                  ),
                  choice(
                    'Oldest first',
                    icon: Icons.arrow_upward_rounded,
                    selected: !s.newestFirst,
                    onTap: () => cubit.setNewestFirst(false),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Reset all',
                      variant: AppButtonVariant.outline,
                      compact: true,
                      onPressed: s.hasAdjustments ? cubit.clearFilters : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: s.visible.length == 1
                          ? 'Show 1 entry'
                          : 'Show ${s.visible.length} entries',
                      compact: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
