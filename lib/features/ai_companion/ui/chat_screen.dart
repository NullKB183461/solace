import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../journal/ui/journal_editor_screen.dart';
import '../cubit/chat_cubit.dart';
import 'chat_history_screen.dart';
import 'widgets/message_bubble.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _bannerVisible = true;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: AppMotion.slow,
        curve: AppMotion.smooth,
      );
    });
  }

  void _send([String? preset]) {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty) return;
    Haptics.light();
    context.read<ChatCubit>().send(text);
    _input.clear();
    _scrollToEnd();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    // Above the floating nav bar normally; above the keyboard when typing.
    final bottomPad = keyboard > 0
        ? keyboard + 8
        : AppSpacing.navClearance - 14;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: BlocConsumer<ChatCubit, ChatState>(
          listenWhen: (a, b) =>
              a.messages.length != b.messages.length || a.typing != b.typing,
          listener: (context, _) => _scrollToEnd(),
          builder: (context, s) {
            return Column(
              children: [
                _Header(hasMessages: s.messages.isNotEmpty),
                if (_bannerVisible)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _PreviewBanner(
                      onClose: () => setState(() => _bannerVisible = false),
                    ),
                  ),
                Expanded(
                  child: s.messages.isEmpty
                      ? _Welcome(onPick: _send)
                      : _MessageList(
                          state: s,
                          controller: _scroll,
                          onQuickReply: _send,
                        ),
                ),
                AnimatedPadding(
                  duration: AppMotion.fast,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
                  child: _Composer(
                    controller: _input,
                    focusNode: _focus,
                    canSend: _input.text.trim().isNotEmpty && !s.typing,
                    onSend: _send,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.hasMessages});

  final bool hasMessages;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final cubit = context.read<ChatCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        12,
        AppSpacing.screen,
        12,
      ),
      child: Row(
        children: [
          const SolaceLogo(size: 50, floating: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Companion', style: text.headlineMedium),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.success,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('Preview · sample replies', style: text.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          if (hasMessages) ...[
            RoundIconButton(
              icon: Icons.add_comment_rounded,
              tooltip: 'New conversation',
              onTap: cubit.newChat,
            ),
            const SizedBox(width: 8),
          ],
          RoundIconButton(
            icon: Icons.history_rounded,
            tooltip: 'Conversations',
            onTap: () => AppRouter.push(context, const ChatHistoryScreen()),
          ),
        ],
      ),
    );
  }
}

class _PreviewBanner extends StatelessWidget {
  const _PreviewBanner({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SoftCard(
      muted: true,
      radius: AppRadius.md,
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: p.plum),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Preview mode: replies are scripted samples, not real AI advice. '
              'Solace is not a substitute for professional help.',
              style: context.text.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
      child: Column(
        children: [
          const SizedBox(height: 4),
          const SolaceLogo(size: 118, floating: true),
          const SizedBox(height: 10),
          Text(
            "Hi, I'm here to listen",
            style: text.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            "Share what's on your mind, or start with one of these.",
            style: text.bodyLarge?.copyWith(
              color: context.palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final s in AppContent.chatSuggestions)
                TagChip(
                  label: s,
                  icon: Icons.auto_awesome_rounded,
                  onTap: () => onPick(s),
                ),
            ],
          ),
        ],
      ).animate().fadeIn(duration: 500.ms),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.state,
    required this.controller,
    required this.onQuickReply,
  });

  final ChatState state;
  final ScrollController controller;
  final ValueChanged<String> onQuickReply;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final messages = state.messages;
    final last = messages.isEmpty ? null : messages.last;
    final showQuick =
        last != null &&
        !last.isUser &&
        !state.typing &&
        state.failedText == null;

    String? lastUserText;
    for (final m in messages.reversed) {
      if (m.isUser) {
        lastUserText = m.text;
        break;
      }
    }

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      children: [
        for (final m in messages)
          MessageBubble(key: ValueKey(m.id), message: m),
        if (state.typing) const TypingIndicator(),
        if (state.failedText != null)
          SoftCard(
            muted: true,
            radius: AppRadius.md,
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded, size: 18, color: p.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Couldn't get a reply.",
                    style: context.text.bodyMedium,
                  ),
                ),
                AppButton(
                  label: 'Retry',
                  variant: AppButtonVariant.ghost,
                  compact: true,
                  expand: false,
                  onPressed: context.read<ChatCubit>().retry,
                ),
              ],
            ),
          ),
        if (showQuick)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 40),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TagChip(
                  label: 'Tell me more',
                  onTap: () => onQuickReply('Tell me more'),
                ),
                if (lastUserText != null)
                  TagChip(
                    label: 'Write about this',
                    icon: Icons.edit_rounded,
                    onTap: () => AppRouter.push(
                      context,
                      JournalEditorScreen(
                        prompt: 'About what I shared: "$lastUserText"',
                      ),
                    ),
                  ),
                TagChip(
                  label: 'Thank you',
                  onTap: () => onQuickReply('Thank you'),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 400.ms, delay: 250.ms),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.canSend,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool canSend;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 24,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: GlassPanel(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(18, 5, 6, 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: context.text.bodyLarge,
                cursorColor: p.primary,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write a message...',
                  hintStyle: context.text.bodyMedium?.copyWith(
                    color: p.textSecondary.withOpacity(0.7),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Tooltip(
                message: 'Send',
                child: PressableScale(
                  onTap: canSend ? onSend : null,
                  child: AnimatedContainer(
                    duration: AppMotion.medium,
                    curve: AppMotion.smooth,
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: canSend
                          ? LinearGradient(colors: [p.primary, p.primaryDeep])
                          : null,
                      color: canSend ? null : p.border,
                    ),
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 22,
                      color: canSend ? p.textOnPrimary : p.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
