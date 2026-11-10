import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/core.dart';
import 'core/di/app_dependencies.dart';
import 'features/ai_companion/cubit/chat_cubit.dart';
import 'features/authentication/cubit/auth_cubit.dart';
import 'features/authentication/ui/sign_in_screen.dart';
import 'features/journal/cubit/journal_cubit.dart';
import 'features/mood_tracking/cubit/mood_cubit.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/cubit/settings_cubit.dart';
import 'features/shell/main_shell.dart';
import 'features/shell/nav_cubit.dart';
import 'features/splash/splash_screen.dart';
import 'shared/shared.dart';

class SolaceApp extends StatelessWidget {
  const SolaceApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SettingsCubit()),
        BlocProvider(create: (_) => NavCubit()),
        BlocProvider(create: (_) => AuthCubit(dependencies.auth)),
        BlocProvider(create: (_) => JournalCubit(dependencies.journal)),
        BlocProvider(create: (_) => MoodCubit(dependencies.mood)),
        BlocProvider(
          create: (_) => ChatCubit(dependencies.chat, dependencies.ai),
        ),
      ],
      child: BlocBuilder<SettingsCubit, SettingsState>(
        buildWhen: (a, b) => a.themeMode != b.themeMode,
        builder: (context, settings) {
          return MaterialApp(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settings.themeMode,
            builder: (context, child) => _Backdrop(child: child),
            home: SplashScreen(nextBuilder: (_) => const AppGate()),
          );
        },
      ),
    );
  }
}

/// Paints the dreamy sky once, behind every route.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final icons = dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [const DreamyBackground(), if (child != null) child!],
      ),
    );
  }
}

/// Chooses the right root screen: onboarding, sign-in, or the app itself.
class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final onboardingDone = context.select(
      (SettingsCubit c) => c.state.onboardingDone,
    );
    final signedIn = context.select((AuthCubit c) => c.state.isAuthenticated);

    final Widget screen = !onboardingDone
        ? const OnboardingScreen(key: ValueKey('onboarding'))
        : !signedIn
        ? const SignInScreen(key: ValueKey('sign-in'))
        : const MainShell(key: ValueKey('shell'));

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 650),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: screen,
    );
  }
}
