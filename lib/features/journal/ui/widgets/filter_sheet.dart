import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/journal_cubit.dart';

/// Mood, category and sort-order filters for the journal list.
class JournalFilterSheet extends StatelessWidget {
  const JournalFilterSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JournalCubit>();
    final text = context.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: BlocBuilder<JournalCubit, JournalState>(
        builder: (context, s) {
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
                  TagChip(
                    label: 'Any',
                    selected: s.moodFilter == null,
                    onTap: () => cubit.setMoodFilter(null),
                  ),
                  for (final mood in Mood.values)
                    TagChip(
                      label: mood.label,
                      selected: s.moodFilter == mood,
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
                  TagChip(
                    label: 'All',
                    selected: s.categoryFilter == null,
                    onTap: () => cubit.setCategoryFilter(null),
                  ),
                  for (final c in AppContent.journalCategories)
                    TagChip(
                      label: c,
                      selected: s.categoryFilter == c,
                      onTap: () => cubit.setCategoryFilter(
                        s.categoryFilter == c ? null : c,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Sort by', style: text.labelMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  TagChip(
                    label: 'Newest first',
                    icon: Icons.arrow_downward_rounded,
                    selected: s.newestFirst,
                    onTap: () => cubit.setNewestFirst(true),
                  ),
                  TagChip(
                    label: 'Oldest first',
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
                      label: 'Clear all',
                      variant: AppButtonVariant.outline,
                      compact: true,
                      onPressed: s.hasFilters || !s.newestFirst
                          ? () {
                              cubit.clearFilters();
                              cubit.setNewestFirst(true);
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Show ${s.visible.length}',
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
