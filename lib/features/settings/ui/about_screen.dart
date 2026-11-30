import 'package:flutter/material.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return ScreenScaffold(
      title: 'About Solace',
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          24 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          const SizedBox(height: 8),
          const Center(child: SolaceLogo(size: 124, floating: true)),
          const SizedBox(height: 8),
          Text(
            'Solace',
            style: text.headlineLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Version ${AppConfig.version} · Preview build',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          Text(
            'Solace is a calm place to write about your days, notice how you feel, and talk '
            'things through. It was made to feel like a quiet room: private, soft, and yours.',
            style: text.bodyLarge?.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          SoftCard(
            muted: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.favorite_border_rounded, color: p.plum),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Solace is not a medical service and does not replace professional care. '
                    'Alex is an AI companion: it can be wrong, is not a therapist, and cannot '
                    'diagnose or treat anything. '
                    'If you are in crisis or may be in danger, please contact your local '
                    'emergency number or a crisis line.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          AppButton(
            label: 'Open-source licenses',
            icon: Icons.description_outlined,
            variant: AppButtonVariant.outline,
            onPressed: () => showLicensePage(
              context: context,
              applicationName: AppConfig.appName,
              applicationVersion: AppConfig.version,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Made with care for quiet moments.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
