import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/core.dart';
import 'core/di/app_dependencies.dart';
import 'data/local/theme_preference.dart';
import 'data/services/notification_service.dart';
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
  const SolaceApp({
    super.key,
    required this.dependencies,
    this.initialThemeMode = ThemeMode.system,
  });

  final AppDependencies dependencies;

  /// This device's last Appearance choice (see [ThemePreference]).
  final ThemeMode initialThemeMode;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: dependencies,
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => SettingsCubit(
              dependencies.settings,
              initialThemeMode: initialThemeMode,
              onThemeModeChanged: ThemePreference.save,
            ),
          ),
          BlocProvider(create: (_) => NavCubit()),
          BlocProvider(create: (_) => AuthCubit(dependencies.auth)),
          BlocProvider(
            create: (_) => JournalCubit(
              dependencies.journal,
              drafts: dependencies.journalDrafts,
            ),
          ),
          BlocProvider(create: (_) => MoodCubit(dependencies.mood)),
          BlocProvider(create: (_) => QuoteCubit(dependencies.quotes)),
          BlocProvider(create: (_) => InsightCubit(dependencies.insights)),
          BlocProvider(
            create: (_) => ChatCubit(dependencies.chat, dependencies.ai),
          ),
        ],
        child: _SessionSync(
          child: _NotificationSync(
            notifications: dependencies.notifications,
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

/// Keeps the device's scheduled notifications (daily reminder, weekly
/// summary, gentle nudges) in step with the saved preferences: scheduled
/// when enabled and allowed, rescheduled when settings change, cancelled
/// when disabled or signed out. The weekly summary's numbers are refreshed
/// whenever journal entries or check-ins change, and on app resume (e.g.
/// after the user allows notifications in system settings).
class _NotificationSync extends StatefulWidget {
  const _NotificationSync({required this.notifications, required this.child});

  final NotificationService notifications;
  final Widget child;

  @override
  State<_NotificationSync> createState() => _NotificationSyncState();
}

class _NotificationSyncState extends State<_NotificationSync>
    with WidgetsBindingObserver {
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  /// Coalesces bursts of changes (e.g. loading entries) into one update.
  void _schedule([Duration delay = const Duration(milliseconds: 600)]) {
    _debounce?.cancel();
    _debounce = Timer(delay, _apply);
  }

  Future<void> _apply() async {
    if (!mounted) return;
    final s = context.read<SettingsCubit>().state;
    final signedIn = context.read<AuthCubit>().state.isAuthenticated;
    final journals = context.read<JournalCubit>().state.entries;
    final moods = context.read<MoodCubit>().state.entries;
    try {
      if (!signedIn) {
        await widget.notifications.cancelAll();
        return;
      }
      await widget.notifications.sync(
        signedIn: signedIn,
        prefs: NotificationPrefs(
          dailyReminder: s.dailyReminder,
          reminderTime: s.reminderTime,
          weeklySummary: s.weeklySummary,
          gentleNudges: s.gentleNudges,
          hideDetails: s.hidePreviews,
        ),
        journals: journals,
        moods: moods,
      );
    } catch (e) {
      debugPrint('Could not update notifications: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (a, b) =>
              a.dailyReminder != b.dailyReminder ||
              a.reminderTime != b.reminderTime ||
              a.weeklySummary != b.weeklySummary ||
              a.gentleNudges != b.gentleNudges ||
              a.hidePreviews != b.hidePreviews,
          listener: (_, _) => _schedule(Duration.zero),
        ),
        BlocListener<AuthCubit, AuthState>(
          listenWhen: (a, b) => a.user?.id != b.user?.id,
          listener: (_, _) => _schedule(),
        ),
        BlocListener<JournalCubit, JournalState>(
          listenWhen: (a, b) => a.entries != b.entries,
          listener: (_, _) => _schedule(),
        ),
        BlocListener<MoodCubit, MoodState>(
          listenWhen: (a, b) => a.entries != b.entries,
          listener: (_, _) => _schedule(),
        ),
      ],
      child: widget.child,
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
        final insights = context.read<InsightCubit>()..reset();
        if (auth.user != null) {
          // Catch up a reflection a missed scheduler run left undone.
          insights.syncWithServer();
          // An Undo still pending from before belongs to whoever was
          // signed in then; it must never restore into this account.
          journal
            ..forgetDeleted()
            ..load();
          mood.load();
          chat.start();
          quote.load();
          settings.loadForUser();
        } else {
          // The next person to sign in starts on Home.
          context.read<NavCubit>().goTo(NavCubit.home);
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
