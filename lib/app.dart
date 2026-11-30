import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/core.dart';
import 'core/di/app_dependencies.dart';
import 'data/services/journal_reminder_service.dart';
import 'features/ai_companion/cubit/chat_cubit.dart';
import 'features/authentication/cubit/auth_cubit.dart';
import 'features/authentication/ui/sign_in_screen.dart';
import 'features/home/cubit/quote_cubit.dart';
import 'features/journal/cubit/journal_cubit.dart';
import 'features/mood_tracking/cubit/insight_cubit.dart';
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
    return RepositoryProvider.value(
      value: dependencies,
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => SettingsCubit(dependencies.settings)),
          BlocProvider(create: (_) => NavCubit()),
          BlocProvider(create: (_) => AuthCubit(dependencies.auth)),
          BlocProvider(create: (_) => JournalCubit(dependencies.journal)),
          BlocProvider(create: (_) => MoodCubit(dependencies.mood)),
          BlocProvider(create: (_) => QuoteCubit(dependencies.quotes)),
          BlocProvider(create: (_) => InsightCubit(dependencies.insights)),
          BlocProvider(
            create: (_) => ChatCubit(dependencies.chat, dependencies.ai),
          ),
        ],
        child: _SessionSync(
          child: _ReminderSync(
            reminders: dependencies.reminders,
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
          ),
        ),
      ),
    );
  }
}

/// Keeps the device's daily journal reminder in step with the saved
/// preference: scheduled when enabled (and notifications are allowed),
/// rescheduled when the time changes, cancelled when disabled or signed out.
class _ReminderSync extends StatelessWidget {
  const _ReminderSync({required this.reminders, required this.child});

  final JournalReminderService reminders;
  final Widget child;

  Future<void> _apply(bool signedIn, SettingsState s) async {
    try {
      if (signedIn &&
          s.dailyReminder &&
          await reminders.notificationsAllowed()) {
        await reminders.scheduleDaily(s.reminderTime);
      } else {
        await reminders.cancel();
      }
    } catch (e) {
      debugPrint('Could not update journal reminder: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (a, b) =>
              a.dailyReminder != b.dailyReminder ||
              a.reminderTime != b.reminderTime,
          listener: (context, s) =>
              _apply(context.read<AuthCubit>().state.isAuthenticated, s),
        ),
        BlocListener<AuthCubit, AuthState>(
          listenWhen: (a, b) => a.user?.id != b.user?.id,
          listener: (context, auth) =>
              _apply(auth.isAuthenticated, context.read<SettingsCubit>().state),
        ),
      ],
      child: child,
    );
  }
}

/// Loads the signed-in user's data when they sign in, and clears it when
/// they sign out, so one user's data never shows for another.
class _SessionSync extends StatelessWidget {
  const _SessionSync({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (a, b) =>
          a.user?.id != b.user?.id || (a.ready != b.ready && b.ready),
      listener: (context, auth) {
        final journal = context.read<JournalCubit>();
        final mood = context.read<MoodCubit>();
        final chat = context.read<ChatCubit>();
        final quote = context.read<QuoteCubit>();
        final settings = context.read<SettingsCubit>();
        // Analyses load per month from the Mood calendar; always start clean.
        context.read<InsightCubit>().reset();
        if (auth.user != null) {
          journal.load();
          mood.load();
          chat.start();
          quote.load();
          settings.loadForUser();
        } else {
          settings.signedOut();
          journal.reset();
          mood.reset();
          chat.reset();
          quote.reset();
        }
      },
      child: child,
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
        children: [const DreamyBackground(), ?child],
      ),
    );
  }
}

/// Chooses the right root screen: onboarding, sign-in, or the app itself.
/// Personal screens are only reachable with an authenticated Firebase user.
class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final onboardingDone = context.select(
      (SettingsCubit c) => c.state.onboardingDone,
    );
    final auth = context.watch<AuthCubit>().state;

    final Widget screen = !auth.ready
        ? const SizedBox.shrink(key: ValueKey('restoring'))
        : auth.isAuthenticated
        ? const MainShell(key: ValueKey('shell'))
        : !onboardingDone
        ? const OnboardingScreen(key: ValueKey('onboarding'))
        : const SignInScreen(key: ValueKey('sign-in'));

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 650),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: screen,
    );
  }
}
