import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../core/di/app_dependencies.dart';
import '../../../data/models/alex_memory.dart';
import '../../../shared/shared.dart';
import '../cubit/memories_cubit.dart';

/// "What Alex remembers": every note Alex keeps about the user, where it
/// came from, and controls to correct or delete each one.
class MemoriesScreen extends StatelessWidget {
  const MemoriesScreen({super.key});

  /// Opens the screen with its own state (dropped when it closes).
  static Future<void> open(BuildContext context) {
    final repository = context.read<AppDependencies>().memories;
    return AppRouter.push(
      context,
      BlocProvider(
        create: (_) => MemoriesCubit(repository)..load(),
        child: const MemoriesScreen(),
      ),
    );
  }

  Future<void> _edit(BuildContext context, AlexMemory memory) async {
    final cubit = context.read<MemoriesCubit>();
    final saved = await showSoftSheet<bool>(
      context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _EditMemorySheet(memory: memory),
      ),
    );
    if (saved == true && context.mounted) {
      AppSnack.show(context, 'Memory updated', kind: SnackKind.success);
    }
  }

  Future<void> _delete(BuildContext context, AlexMemory memory) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this memory?',
      message:
          "Alex won't know or use it any more. This can't be undone, but "
          'Alex may note it again if you bring it up in a later chat.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final cubit = context.read<MemoriesCubit>();
    final error = await cubit.delete(memory.id);
    if (!context.mounted) return;
    if (error == null) {
      AppSnack.show(context, 'Memory deleted', kind: SnackKind.success);
    } else {
      AppSnack.show(
        context,
        error,
        kind: SnackKind.error,
        actionLabel: 'Retry',
        onAction: () {
          if (context.mounted) _delete(context, memory);
        },
      );
    }
  }

  Future<void> _deleteAll(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete everything Alex remembers?',
      message:
          'Every memory on this page is deleted for good. Your conversations '
          "stay, and Alex may note new things you share later.",
      confirmLabel: 'Delete all',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final error = await context.read<MemoriesCubit>().deleteAll();
    if (!context.mounted) return;
    AppSnack.show(
      context,
      error ?? 'All memories deleted',
      kind: error == null ? SnackKind.success : SnackKind.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'What Alex remembers',
      child: BlocBuilder<MemoriesCubit, MemoriesState>(
        builder: (context, s) {
          if (s.status == LoadStatus.loading && s.memories.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.status == LoadStatus.error) {
            return ErrorState(
              title: "Couldn't load Alex's memories",
              message: 'Check your connection and try again.',
              onRetry: context.read<MemoriesCubit>().load,
            );
          }
          final inUse = s.inUse;
          final retired = s.retired;
          return RefreshIndicator(
            onRefresh: context.read<MemoriesCubit>().load,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screen,
                8,
                AppSpacing.screen,
                24 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                const _Intro(),
                if (s.offline) ...[
                  const SizedBox(height: 12),
                  const _OfflineNote(),
                ],
                const SizedBox(height: 18),
                if (s.memories.isEmpty)
                  const _Empty()
                else ...[
                  if (inUse.isNotEmpty) ...[
                    _SectionTitle(
                      'In use',
                      count: inUse.length,
                      note:
                          'Alex may draw on these when they relate to what '
                          "you're talking about.",
                    ),
                    for (final m in inUse)
                      _MemoryCard(
                        memory: m,
                        busy: s.busy.contains(m.id),
                        onEdit: () => _edit(context, m),
                        onDelete: () => _delete(context, m),
                      ),
                  ],
                  if (retired.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _SectionTitle(
                      'No longer used',
                      count: retired.length,
                      note:
                          'Alex stopped using these because things changed '
                          'or you asked it to forget. They stay stored until '
                          'you delete them.',
                    ),
                    for (final m in retired)
                      _MemoryCard(
                        memory: m,
                        busy: s.busy.contains(m.id),
                        onDelete: () => _delete(context, m),
                      ),
                  ],
                  const SizedBox(height: 14),
                  AppButton(
                    label: 'Delete all memories',
                    icon: Icons.delete_outline_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: s.offline || s.busy.isNotEmpty
                        ? null
                        : () => _deleteAll(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Deleting a conversation doesn't remove memories that "
                    'came from it. Manage those here.',
                    style: context.text.bodySmall,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SoftCard(
      muted: true,
      radius: AppRadius.md,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_outlined, size: 20, color: p.plum),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "Alex keeps short notes about things you've shared, so later "
              'chats can pick up where you left off. A few related notes are '
              'given to Alex with each message, to shape its replies to you. '
              'They are never shown to anyone else.\n\n'
              "Alex can get things wrong. Notes marked \"Alex's impression\" "
              "are Alex's guesses, not something you said. Correct anything "
              "that's off, or delete what you'd rather Alex didn't keep.",
              style: context.text.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.cloud_off_rounded, size: 18, color: p.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            "You're offline, so this is the copy saved on this phone. "
            'Connect to the internet to correct or delete memories.',
            style: context.text.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(
            Icons.bookmark_border_rounded,
            size: 40,
            color: context.palette.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            "Alex hasn't saved anything about you yet",
            style: context.text.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'When you share something worth keeping in mind, like a goal or '
            'what helps you, it will appear here.',
            style: context.text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.count, required this.note});

  final String title;
  final int count;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              '${title.toUpperCase()} · $count',
              style: context.text.labelSmall?.copyWith(letterSpacing: 1.2),
            ),
          ),
          const SizedBox(height: 4),
          Text(note, style: context.text.bodySmall),
        ],
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({
    required this.memory,
    required this.busy,
    required this.onDelete,
    this.onEdit,
  });

  final AlexMemory memory;
  final bool busy;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final source = memory.inferred ? "Alex's impression" : 'You said this';
    final date =
        memory.updatedAt.isAfter(
          memory.createdAt.add(const Duration(minutes: 1)),
        )
        ? 'Updated ${AppDates.shortDate(memory.updatedAt)}'
        : 'Saved ${AppDates.shortDate(memory.createdAt)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        radius: AppRadius.md,
        padding: const EdgeInsets.fromLTRB(16, 14, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    memory.content,
                    style: text.bodyMedium?.copyWith(
                      color: memory.active ? null : p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Label(
                        icon: memory.inferred
                            ? Icons.psychology_alt_outlined
                            : Icons.record_voice_over_outlined,
                        text: source,
                      ),
                      _Label(text: memory.categoryLabel),
                      _Label(text: date),
                    ],
                  ),
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              Column(
                children: [
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Correct this memory',
                      onPressed: onEdit,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: p.accentText,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Delete this memory',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: p.textSecondary),
          const SizedBox(width: 4),
        ],
        Text(text, style: context.text.labelSmall),
      ],
    );
  }
}

class _EditMemorySheet extends StatefulWidget {
  const _EditMemorySheet({required this.memory});

  final AlexMemory memory;

  @override
  State<_EditMemorySheet> createState() => _EditMemorySheetState();
}

class _EditMemorySheetState extends State<_EditMemorySheet> {
  late final _text = TextEditingController(text: widget.memory.content);
  bool _saving = false;

  /// Shown inside the sheet: a snackbar would sit under it.
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_text.text.trim() == widget.memory.content) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await context.read<MemoriesCubit>().correct(
      widget.memory.id,
      _text.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    Haptics.medium();
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Correct this memory', style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            "Write it the way you'd like Alex to understand it. Your version "
            'replaces the old one completely.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Memory',
            controller: _text,
            minLines: 2,
            maxLines: 5,
            autofocus: true,
            enabled: !_saving,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: context.text.bodyMedium?.copyWith(color: p.danger),
              ),
            ),
          ],
          const SizedBox(height: 18),
          AppButton(
            label: _error != null ? 'Try again' : 'Save',
            icon: Icons.check_rounded,
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
