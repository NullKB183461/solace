import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/journal_cubit.dart';
import 'journal_editor_screen.dart';

class JournalDetailScreen extends StatelessWidget {
  const JournalDetailScreen({super.key, required this.entryId});

  final String entryId;

  JournalEntry? _find(JournalState s) {
    for (final e in s.entries) {
      if (e.id == entryId) return e;
    }
    return null;
  }

  Future<void> _delete(BuildContext context, JournalEntry entry) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message: 'You can undo right after, but it will be gone once the message disappears.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final cubit = context.read<JournalCubit>();
    final removed = await cubit.delete(entry.id);
    if (!context.mounted) return;
    AppSnack.show(
      context,
      'Entry deleted',
      actionLabel: 'Undo',
      onAction: () {
        if (removed != null) cubit.restore(removed);
      },
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<JournalCubit, JournalState>(
      builder: (context, state) {
        final entry = _find(state);
        if (entry == null) {
          // Deleted (here or on another device), or not loaded yet.
          return ScreenScaffold(
            title: 'Entry',
            child: state.status == LoadStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : EmptyState(
                    kind: IllustrationKind.notebook,
                    title: 'This entry is no longer here',
                    message: 'It may have been deleted. Your other entries are safe.',
                    actionLabel: 'Back to journal',
                    actionIcon: Icons.arrow_back_rounded,
                    onAction: () => Navigator.of(context).maybePop(),
                  ),
          );
        }
        final p = context.palette;
        final text = context.text;
        return ScreenScaffold(
          title: 'Entry',
          subtitle: AppDates.relativeDay(entry.createdAt),
          actions: [
            RoundIconButton(
              icon: Icons.edit_rounded,
              tooltip: 'Edit entry',
              onTap: () =>
                  AppRouter.push(context, JournalEditorScreen(entry: entry)),
            ),
            RoundIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Delete entry',
              onTap: () => _delete(context, entry),
            ),
          ],
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              32 + MediaQuery.of(context).padding.bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.displayTitle, style: text.headlineLarge),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 16,
                          color: p.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${AppDates.fullDate(entry.createdAt)} · ${AppDates.time(entry.createdAt)}',
                            style: text.bodyMedium?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (entry.mood != null)
                          Container(
                            padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                            decoration: BoxDecoration(
                              color: moodColor(entry.mood!)
                                  .withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MoodFace(mood: entry.mood!, size: 30),
                                const SizedBox(width: 8),
                                Text(
                                  entry.mood!.label,
                                  style: text.labelMedium,
                                ),
                              ],
                            ),
                          ),
                        TagChip(label: entry.category, selected: true),
                        for (final t in entry.tags) TagChip(label: '#$t'),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SoftCard(
                      padding: const EdgeInsets.all(20),
                      child: SelectableText(
                        entry.content,
                        style: text.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${entry.wordCount} words${entry.updatedAt.isAfter(entry.createdAt.add(const Duration(minutes: 1))) ? ' · edited ${AppDates.shortDate(entry.updatedAt)}' : ''}',
                        style: text.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Copy text',
                            icon: Icons.copy_rounded,
                            variant: AppButtonVariant.soft,
                            compact: true,
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text:
                                      '${entry.displayTitle}\n\n${entry.content}',
                                ),
                              );
                              if (context.mounted) {
                                AppSnack.show(
                                  context,
                                  'Copied to clipboard',
                                  kind: SnackKind.success,
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppButton(
                            label: 'Edit',
                            icon: Icons.edit_rounded,
                            compact: true,
                            onPressed: () => AppRouter.push(
                              context,
                              JournalEditorScreen(entry: entry),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
