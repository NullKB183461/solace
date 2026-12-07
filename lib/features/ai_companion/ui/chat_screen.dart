import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../core/safety/crisis_signal.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../journal/ui/journal_editor_screen.dart';
import '../cubit/chat_cubit.dart';
import 'conversation_history_panel.dart';
import 'memories_screen.dart';
import 'widgets/message_bubble.dart';
import 'widgets/support_sheet.dart';

/// Crisis resources and what Alex is; also linked to Alex's memories.
void _openSupport(BuildContext context) => showSupportSheet(
  context,
  onMemories: () => MemoriesScreen.open(context),
);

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
    _scroll.addListener(_maybeLoadOlder);
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The list is reversed, so the oldest messages are at maxScrollExtent.
  void _maybeLoadOlder() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 120) {
      context.read<ChatCubit>().loadOlder();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(0, duration: AppMotion.slow, curve: AppMotion.smooth);
    });
  }

  void _send([String? preset]) {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || context.read<ChatCubit>().state.typing) return;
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
          listener: (context, s) {
            // Don't yank the view when older messages are prepended.
            if (!s.loadingMore) _scrollToEnd();
          },
          builder: (context, s) {
            return Column(
              children: [
                _Header(state: s),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: ModeSelector(
                    mode: s.mode,
                    onChanged: (m) {
                      Haptics.light();
                      context.read<ChatCubit>().setMode(m);
                    },
                  ),
                ),
                if (_bannerVisible)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _SafetyBanner(
                      onClose: () => setState(() => _bannerVisible = false),
                      onHelp: () => _openSupport(context),
                    ),
                  ),
                Expanded(child: _body(s)),
                AnimatedPadding(
                  duration: AppMotion.fast,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
                  child: _Composer(
                    controller: _input,
                    focusNode: _focus,
                    canSend:
                        _input.text.trim().isNotEmpty &&
                        !s.typing &&
                        s.messagesStatus != LoadStatus.loading,
                    sending: s.typing,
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

  Widget _body(ChatState s) {
    if (s.messagesStatus == LoadStatus.loading) {
      return const Center(
        child: _SoftSpinner(label: 'Opening conversation...'),
      );
    }
    if (s.messagesStatus == LoadStatus.error) {
      return ErrorState(
        title: "Couldn't open this conversation",
        message: 'Check your connection and try again.',
        onRetry: context.read<ChatCubit>().retryLoadMessages,
      );
    }
    if (s.messages.isEmpty) return _Welcome(mode: s.mode, onPick: _send);
    return _MessageList(state: s, controller: _scroll, onQuickReply: _send);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final cubit = context.read<ChatCubit>();
    final status = state.typing
        ? 'Alex is thinking...'
        : state.isDraft
        ? 'AI companion · ${state.mode.shortLabel} mode'
        : state.title;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen - 6,
        10,
        AppSpacing.screen,
        10,
      ),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.menu_rounded,
            tooltip: 'Conversation history',
            onTap: () => showConversationHistory(context),
          ),
          const SizedBox(width: 10),
          const SolaceLogo(size: 44, floating: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Alex', style: text.headlineMedium),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: state.typing ? p.gold : p.success,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        status,
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Always here, even after the intro notice is dismissed.
          RoundIconButton(
            icon: Icons.health_and_safety_outlined,
            tooltip: 'Support and safety',
            onTap: () => _openSupport(context),
          ),
          if (state.messages.isNotEmpty) ...[
            const SizedBox(width: 8),
            RoundIconButton(
              icon: Icons.add_comment_rounded,
              tooltip: 'New chat',
              onTap: () {
                Haptics.light();
                cubit.newChat();
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Friend / Psychologist-inspired switch. Changes Alex's actual behaviour
/// from the next reply, and is saved per conversation.
class ModeSelector extends StatelessWidget {
  const ModeSelector({super.key, required this.mode, required this.onChanged});

  final AlexMode mode;
  final ValueChanged<AlexMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final m in AlexMode.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: m == mode,
                label: '${m.label} mode. ${m.blurb}',
                child: Tooltip(
                  message: m.blurb,
                  child: PressableScale(
                    onTap: () => onChanged(m),
                    scale: 0.97,
                    child: AnimatedContainer(
                      duration: AppMotion.medium,
                      curve: AppMotion.smooth,
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: m == mode
                            ? p.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            m == AlexMode.friend
                                ? Icons.favorite_border_rounded
                                : Icons.psychology_outlined,
                            size: 17,
                            color: m == mode ? p.accentText : p.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              m.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelMedium?.copyWith(
                                color: m == mode
                                    ? p.accentText
                                    : p.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner({required this.onClose, required this.onHelp});

  final VoidCallback onClose;
  final VoidCallback onHelp;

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alex is an AI companion, not a therapist or crisis '
                  'service, and it can get things wrong. If you are in '
                  'danger, contact your local emergency number.',
                  style: context.text.bodySmall,
                ),
                TextButton(
                  onPressed: onHelp,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(48, 40),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    alignment: Alignment.centerLeft,
                  ),
                  child: Text(
                    'Find help and learn about Alex',
                    style: context.text.labelLarge?.copyWith(
                      color: p.accentText,
                    ),
                  ),
                ),
              ],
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
  const _Welcome({required this.mode, required this.onPick});

  final AlexMode mode;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
      child: Column(
        children: [
          const SizedBox(height: 4),
          const SolaceLogo(size: 104, floating: true),
          const SizedBox(height: 10),
          Text(
            "Hi, I'm Alex",
            style: text.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            mode == AlexMode.friend
                ? "I'm here to listen. Tell me about your day, vent, or just think out loud."
                : "Let's slow down and look at what's on your mind together, at your pace.",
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
        state.failedMessageId == null;

    // Keep help in view while a recent message may signal a crisis, even
    // if Alex couldn't reply.
    final recent = messages.length > 6
        ? messages.sublist(messages.length - 6)
        : messages;
    final showSupport = recent.any(
      (m) => m.crisis || (m.isUser && mayIndicateCrisis(m.text)),
    );

    String? lastUserText;
    for (final m in messages.reversed) {
      if (m.isUser) {
        lastUserText = m.text;
        break;
      }
    }

    // Built newest-first because the list is reversed (bottom-anchored).
    final children = <Widget>[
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
      if (showSupport)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: SupportCard(onOpen: () => _openSupport(context)),
        ),
      if (state.failedMessageId != null)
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
                  state.errorMessage ?? "Couldn't get a reply.",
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
      if (state.typing) const TypingIndicator(),
      for (final m in messages.reversed)
        MessageBubble(key: ValueKey(m.id), message: m),
      if (state.loadingMore)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: _SoftSpinner()),
        ),
    ];

    return ListView(
      controller: controller,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      children: children,
    );
  }
}

class _SoftSpinner extends StatelessWidget {
  const _SoftSpinner({this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: p.primary),
        ),
        if (label != null) ...[
          const SizedBox(height: 12),
          Text(label!, style: context.text.bodySmall),
        ],
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.canSend,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool canSend;
  final bool sending;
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
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                style: context.text.bodyLarge,
                cursorColor: p.primary,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  hintText: sending ? 'Alex is replying...' : 'Message Alex...',
                  hintStyle: context.text.bodyMedium?.copyWith(
                    color: p.textSecondary.withValues(alpha: 0.7),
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
                    child: sending
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.textSecondary,
                            ),
                          )
                        : Icon(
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
