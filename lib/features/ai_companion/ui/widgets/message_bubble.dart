import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';

/// One chat message. User messages are olive and right-aligned; companion
/// messages are soft ivory and left-aligned.
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isUser = message.isUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.76;

    final bubbleCore = Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: isUser
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.primary, p.primaryDeep],
              )
            : null,
        color: isUser ? null : p.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 20),
        ),
        border: isUser ? null : Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 16,
            spreadRadius: -6,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        message.text,
        style: context.text.bodyLarge?.copyWith(
          fontSize: 15.5,
          height: 1.45,
          color: isUser ? p.textOnPrimary : p.textPrimary,
        ),
      ),
    );

    // A message still on its way is drawn slightly faded.
    final bubble = AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: message.status == MessageStatus.sending ? 0.7 : 1,
      child: bubbleCore,
    );

    final content = Column(
      crossAxisAlignment: isUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        bubble,
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 6, right: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.status == MessageStatus.failed) ...[
                Icon(Icons.error_outline_rounded, size: 13, color: p.danger),
                const SizedBox(width: 4),
              ],
              Text(
                switch (message.status) {
                  MessageStatus.sending => 'Sending...',
                  MessageStatus.failed => 'Not sent',
                  MessageStatus.sent => AppDates.time(message.sentAt),
                },
                style: context.text.labelSmall?.copyWith(
                  color: message.status == MessageStatus.failed
                      ? p.danger
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: SolaceLogo(size: 32),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(child: content),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 380.ms)
        .slideY(
          begin: 0.12,
          end: 0,
          duration: 380.ms,
          curve: Curves.easeOutCubic,
        );
  }
}

/// Three softly bouncing dots while the companion is "thinking".
class TypingIndicator extends StatelessWidget {
  const TypingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const SolaceLogo(size: 32),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border.all(color: p.border),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.only(right: i == 2 ? 0 : 5),
                    child:
                        Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.plum.withValues(alpha: 0.7),
                              ),
                            )
                            .animate(
                              delay: (i * 160).ms,
                              onPlay: (c) => c.repeat(reverse: true),
                            )
                            .moveY(
                              begin: 0,
                              end: -5,
                              duration: 450.ms,
                              curve: Curves.easeInOut,
                            )
                            .fade(begin: 0.45, end: 1, duration: 450.ms),
                  ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 250.ms);
  }
}
