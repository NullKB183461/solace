import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../journal_detail_screen.dart';

class EntryCard extends StatelessWidget {
  const EntryCard({super.key, required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final hidePreview = context.select(
      (SettingsCubit c) => c.state.hidePreviews,
    );

    return SoftCard(
      onTap: () =>
          AppRouter.push(context, JournalDetailScreen(entryId: entry.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.displayTitle,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${AppDates.relativeDay(entry.createdAt)} · ${AppDates.time(entry.createdAt)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              if (entry.mood != null) ...[
                const SizedBox(width: 12),
                MoodFace(mood: entry.mood!, size: 38, announce: true),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (hidePreview)
            Row(
              children: [
                Icon(
                  Icons.visibility_off_rounded,
                  size: 16,
                  color: p.textSecondary,
                ),
                const SizedBox(width: 6),
                Text('Preview hidden', style: text.bodySmall),
              ],
            )
          else
            Text(
              entry.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TagChip(label: entry.category, selected: true, small: true),
              for (final tag in entry.tags.take(3))
                TagChip(label: '#$tag', small: true),
            ],
          ),
        ],
      ),
    );
  }
}
