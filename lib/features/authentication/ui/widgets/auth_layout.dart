import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';

/// Shared frame for sign-in, register and forgot-password.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child:
              Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showBack)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: RoundIconButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        )
                      else
                        const SizedBox(height: 44),
                      const SizedBox(height: 8),
                      const Center(child: SolaceLogo(size: 92, floating: true)),
                      const SizedBox(height: 16),
                      Text(title, style: context.text.headlineLarge),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: context.text.bodyLarge?.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      child,
                    ],
                  )
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.03, end: 0, curve: Curves.easeOut),
        ),
      ),
    );
  }
}

/// Inline error message shown above a form's button.
class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner({super.key, required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedSize(
      duration: AppMotion.medium,
      curve: AppMotion.smooth,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: p.danger.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: p.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message!,
                        style: context.text.bodyMedium?.copyWith(
                          color: p.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().shakeX(hz: 4, amount: 4, duration: 350.ms),
            ),
    );
  }
}
