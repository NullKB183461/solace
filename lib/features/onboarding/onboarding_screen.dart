import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/core.dart';
import '../../shared/shared.dart';
import '../settings/cubit/settings_cubit.dart';

class _Slide {
  const _Slide(this.title, this.body, this.kind);
  final String title;
  final String body;

  /// Null means "show the Solace logo".
  final IllustrationKind? kind;
}

const _slides = <_Slide>[
  _Slide(
    'Welcome to Solace',
    'A quiet place to write, notice how you feel, and talk things through, at your own pace.',
    null,
  ),
  _Slide(
    'Write it out, gently',
    'Capture your day in your own words. Add a mood, a few tags, and let your thoughts settle on the page.',
    IllustrationKind.notebook,
  ),
  _Slide(
    'Notice how you feel',
    'Check in with a tap and watch gentle patterns appear across your week and month.',
    IllustrationKind.moods,
  ),
  _Slide(
    'Someone to talk to',
    'Alex is a calm, psychology-inspired AI companion who helps you make sense of what you feel. Not a substitute for professional care.',
    IllustrationKind.chat,
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _slides.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() => context.read<SettingsCubit>().completeOnboarding();

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(duration: AppMotion.slow, curve: AppMotion.smooth);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                8,
                AppSpacing.screen,
                0,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedOpacity(
                  opacity: _isLast ? 0 : 1,
                  duration: AppMotion.fast,
                  child: AppButton(
                    label: 'Skip',
                    variant: AppButtonVariant.ghost,
                    compact: true,
                    expand: false,
                    onPressed: _isLast ? null : _finish,
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) =>
                    _SlideView(slide: _slides[i], active: i == _page),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.medium,
                    curve: AppMotion.smooth,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? p.primary
                          : p.accent.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: AppButton(
                label: _isLast ? 'Get started' : 'Continue',
                icon: _isLast ? Icons.arrow_forward_rounded : null,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide, required this.active});

  final _Slide slide;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final art = slide.kind == null
        ? const SolaceLogo(size: 190, floating: true)
        : SoftIllustration(kind: slide.kind!, size: 280);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          art
              .animate(target: active ? 1 : 0)
              .fadeIn(duration: 600.ms)
              .scale(
                begin: const Offset(0.92, 0.92),
                end: const Offset(1, 1),
                duration: 600.ms,
              ),
          const SizedBox(height: 28),
          Text(
                slide.title,
                style: text.headlineLarge,
                textAlign: TextAlign.center,
              )
              .animate(target: active ? 1 : 0)
              .fadeIn(duration: 500.ms, delay: 120.ms),
          const SizedBox(height: 12),
          Text(
                slide.body,
                style: text.bodyLarge?.copyWith(
                  color: context.palette.textSecondary,
                ),
                textAlign: TextAlign.center,
              )
              .animate(target: active ? 1 : 0)
              .fadeIn(duration: 500.ms, delay: 220.ms),
        ],
      ),
    );
  }
}
