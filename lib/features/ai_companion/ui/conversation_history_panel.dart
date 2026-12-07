import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/chat_cubit.dart';

/// Opens the conversation history as a side panel that slides in from the
/// left over the whole screen (including the nav bar). Tap outside, swipe
/// left, or press the collapse button to hide it again.
Future<void> showConversationHistory(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close conversation history',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: AppMotion.medium,
    pageBuilder: (_, _, _) => const _HistoryPanel(),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.smooth,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

class _HistoryPanel extends StatelessWidget {
  const _HistoryPanel();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = (MediaQuery.of(context).size.width * 0.86).clamp(0.0, 360.0);
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        // Swipe left to collapse.
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -250) Navigator.of(context).pop();
        },
        child: Material(
          color: p.surface,
          elevation: 12,
          shadowColor: p.shadow,
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(28),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: SafeArea(
              right: false,
              child: BlocBuilder<ChatCubit, ChatState>(
                builder: (context, s) => _PanelBody(state: s),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelBody extends StatelessWidget {
  const _PanelBody({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final cubit = context.read<ChatCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 10, 6),
          child: Row(
            children: [
              Expanded(child: Text('Conversations', style: text.headlineSmall)),
              IconButton(
                tooltip: 'Collapse history',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.keyboard_double_arrow_left_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: AppButton(
            label: 'New chat',
            icon: Icons.add_rounded,
            onPressed: () {
              cubit.newChat();
              Navigator.of(context).pop();
            },
          ),
        ),
        Expanded(child: _list(context)),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final cubit = context.read<ChatCubit>();
    if (state.status == LoadStatus.loading) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: EntryListSkeleton(count: 4),
      );
    }
    if (state.status == LoadStatus.error) {
      return ErrorState(
        title: "Couldn't load your conversations",
        message: 'Check your connection and try again.',
        onRetry: cubit.reloadSessions,
      );
    }
    if (state.sessions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Your conversations with Alex will appear here.',
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
      );
    }

    final groups = _group(state.sessions);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        for (final g in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
            child: Text(
              g.label.toUpperCase(),
              style: context.text.labelSmall?.copyWith(letterSpacing: 1.1),
            ),
          ),
          for (final s in g.sessions)
            _SessionTile(
              session: s,
              isCurrent: s.id == state.conversationId,
            ),
        ],
      ],
    );
  }

  static List<_Group> _group(List<ChatSession> sessions) {
    final today = AppDates.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final week = today.subtract(const Duration(days: 7));
    final buckets = <String, List<ChatSession>>{};
    for (final s in sessions) {
      final d = AppDates.dateOnly(s.updatedAt);
      final label = d == today
          ? 'Today'
          : d == yesterday
          ? 'Yesterday'
          : d.isAfter(week)
          ? 'Previous 7 days'
          : 'Earlier';
      buckets.putIfAbsent(label, () => []).add(s);
    }
    return [
      for (final label in ['Today', 'Yesterday', 'Previous 7 days', 'Earlier'])
        if (buckets[label] != null) _Group(label, buckets[label]!),
    ];
  }
}

class _Group {
  const _Group(this.label, this.sessions);
  final String label;
  final List<ChatSession> sessions;
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.isCurrent});

  final ChatSession session;
  final bool isCurrent;

  Future<void> _rename(BuildContext context) async {
    final cubit = context.read<ChatCubit>();
    final controller = TextEditingController(text: session.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename conversation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().isEmpty) return;
    try {
      await cubit.rename(session.id, title);
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, "Couldn't rename it. Try again.", kind: SnackKind.error);
      }
    }
  }

  Future<bool> _confirmDelete(BuildContext context) => confirmDialog(
    context,
    title: 'Delete this conversation?',
    message: 'Its messages will be removed. Things Alex has learned about you stay until you delete them.',
    confirmLabel: 'Delete',
    destructive: true,
  );

  Future<void> _delete(BuildContext context) async {
    final cubit = context.read<ChatCubit>();
    try {
      await cubit.deleteSession(session.id);
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, "Couldn't delete it. Try again.", kind: SnackKind.error);
      }
      cubit.reloadSessions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final cubit = context.read<ChatCubit>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Dismissible(
        key: ValueKey(session.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirmDelete(context),
        onDismissed: (_) => _delete(context),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: p.danger.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(Icons.delete_outline_rounded, color: p.danger),
        ),
        child: Material(
          color: isCurrent ? p.primary.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () {
              Navigator.of(context).pop();
              if (!isCurrent) cubit.openSession(session.id);
            },
            onLongPress: () => _rename(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  Icon(
                    session.mode == AlexMode.friend
                        ? Icons.favorite_border_rounded
                        : Icons.psychology_outlined,
                    size: 18,
                    color: p.plum,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (session.preview.isNotEmpty &&
                            !context.select(
                              (SettingsCubit c) => c.state.hidePreviews,
                            )) ...[
                          const SizedBox(height: 2),
                          Text(
                            session.preview,
                            style: text.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: Icon(Icons.more_horiz_rounded, color: p.textSecondary, size: 20),
                    onSelected: (v) async {
                      if (v == 'rename') {
                        await _rename(context);
                      } else if (v == 'delete' && await _confirmDelete(context)) {
                        if (context.mounted) await _delete(context);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
