import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';

const _helplineDirectory = 'findahelpline.com';

/// Crisis resources and what Alex is (and isn't). Always reachable from the
/// chat header, whether or not the intro notice was dismissed.
Future<void> showSupportSheet(
  BuildContext context, {
  VoidCallback? onMemories,
}) {
  return showSoftSheet<void>(
    context,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
      ),
      child: _SupportSheet(onMemories: onMemories),
    ),
  );
}

class _SupportSheet extends StatelessWidget {
  const _SupportSheet({this.onMemories});

  final VoidCallback? onMemories;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Support and safety', style: text.headlineSmall),
          const SizedBox(height: 16),
          const _Block(
            icon: Icons.emergency_outlined,
            urgent: true,
            title: "If you're in danger right now",
            body:
                'Call your local emergency number (such as 911 or 112), or go '
                'to the nearest emergency department. If you can, tell '
                "someone near you what's happening.",
          ),
          const _Block(
            icon: Icons.support_agent_rounded,
            title: 'If you are thinking about suicide or self-harm',
            body:
                'You deserve support from a real person. Contact a crisis '
                'line in your country: $_helplineDirectory lists free, '
                'confidential helplines around the world. Reaching out to '
                'someone you trust can help too.',
            trailing: _CopyLink(),
          ),
          const _Block(
            icon: Icons.smart_toy_outlined,
            title: 'About Alex',
            body:
                "Alex is an AI, not a person. It can't call anyone for help "
                "or know where you are, and it can misunderstand you or get "
                "things wrong. It isn't a therapist, doctor or crisis "
                "service, and it doesn't diagnose or treat anything.",
          ),
          const _Block(
            icon: Icons.psychology_outlined,
            title: 'How Alex supports you',
            body:
                'Alex listens, reflects back what it hears, and helps you '
                'look at thoughts and feelings with ideas drawn from '
                'psychology, like reframing a worry or grounding yourself '
                'when things feel like too much. It draws on psychology, but '
                "it isn't therapy. Alex encourages you to lean on the people "
                'in your life and on professionals when things are hard.',
          ),
          if (onMemories != null)
            AppButton(
              label: 'What Alex remembers',
              icon: Icons.auto_awesome_outlined,
              variant: AppButtonVariant.soft,
              onPressed: () {
                Navigator.of(context).pop();
                onMemories!();
              },
            ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.icon,
    required this.title,
    required this.body,
    this.urgent = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool urgent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: urgent ? p.danger : p.plum),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: text.titleMedium),
                ),
                const SizedBox(height: 4),
                Text(body, style: text.bodyMedium?.copyWith(height: 1.45)),
                ?trailing,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyLink extends StatelessWidget {
  const _CopyLink();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: AppButton(
        label: 'Copy $_helplineDirectory',
        icon: Icons.copy_rounded,
        variant: AppButtonVariant.ghost,
        compact: true,
        expand: false,
        onPressed: () async {
          await Clipboard.setData(
            const ClipboardData(text: 'https://$_helplineDirectory'),
          );
          Haptics.light();
        },
      ),
    );
  }
}

/// Shown in the conversation when a message may signal a crisis, so help is
/// in view right where the person is, even if Alex can't reply.
class SupportCard extends StatelessWidget {
  const SupportCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      child: SoftCard(
        radius: AppRadius.md,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.favorite_rounded, size: 20, color: p.plum),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "You don't have to go through this alone. If you might be "
                    'in danger, call your local emergency number now. A crisis '
                    'line can also talk with you any time.',
                    style: context.text.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Find help now',
                icon: Icons.support_agent_rounded,
                compact: true,
                expand: false,
                onPressed: onOpen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
