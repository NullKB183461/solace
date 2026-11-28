import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/chat_cubit.dart';

class ChatHistoryScreen extends StatelessWidget {
  const ChatHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChatCubit>();
    return ScreenScaffold(
      title: 'Conversations',
      actions: [
        AppButton(
          label: 'New',
          icon: Icons.add_rounded,
          compact: true,
          expand: false,
          onPressed: () {
            cubit.newChat();
            Navigator.of(context).pop();
          },
        ),
      ],
      child: BlocBuilder<ChatCubit, ChatState>(
        builder: (context, s) {
          if (s.status == LoadStatus.loading) {
            return const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screen + 4,
                8,
                AppSpacing.screen + 4,
                0,
              ),
              child: EntryListSkeleton(count: 3),
            );
          }
          if (s.status == LoadStatus.error) {
            return ErrorState(onRetry: cubit.load);
          }
          if (s.sessions.isEmpty) {
            return EmptyState(
              kind: IllustrationKind.chat,
              title: 'No conversations yet',
              message: 'Start a chat and it will be saved here so you can come back to it.',
              actionLabel: 'Start a chat',
              actionIcon: Icons.chat_bubble_rounded,
              onAction: () {
                cubit.newChat();
                Navigator.of(context).pop();
              },
            );
          }
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              24 + MediaQuery.of(context).padding.bottom,
            ),
            itemCount: s.sessions.length,
            itemBuilder: (context, i) => _SessionTile(
              session: s.sessions[i],
              isCurrent: s.sessions[i].id == s.current.id,
            ),
          );
        },
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.isCurrent});

  final ChatSession session;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final cubit = context.read<ChatCubit>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: ValueKey(session.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => confirmDialog(
          context,
          title: 'Delete this conversation?',
          message: 'It will be removed from your history.',
          confirmLabel: 'Delete',
          destructive: true,
        ),
        onDismissed: (_) => cubit.deleteSession(session.id),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: p.danger.withOpacity(0.16),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Icon(Icons.delete_outline_rounded, color: p.danger),
        ),
        child: SoftCard(
          onTap: () {
            cubit.openSession(session.id);
            Navigator.of(context).pop();
          },
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.accent.withOpacity(0.3),
                ),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: p.plum,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      session.preview,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppDates.relativeDay(session.updatedAt),
                    style: text.labelSmall,
                  ),
                  if (isCurrent) ...[
                    const SizedBox(height: 6),
                    Icon(Icons.circle, size: 9, color: p.primary),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
