import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/core.dart';
import '../../core/di/app_dependencies.dart';
import '../../data/services/notification_service.dart';
import '../ai_companion/ui/chat_screen.dart';
import '../home/cubit/quote_cubit.dart';
import '../home/ui/home_screen.dart';
import '../journal/ui/journal_list_screen.dart';
import '../mood_tracking/cubit/insight_cubit.dart';
import '../mood_tracking/ui/mood_screen.dart';
import '../profile/ui/profile_screen.dart';
import 'nav_cubit.dart';
import 'widgets/floating_alex_button.dart';
import 'widgets/nav_bar.dart';
import 'widgets/shell_navigation_scope.dart';
import 'widgets/tab_pager.dart';

/// Tabs (swipe between them, see [TabPager]) + floating glass navigation
/// bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  StreamSubscription<NotificationTarget>? _taps;
  late final PageController _pages;

  @override
  void initState() {
    super.initState();
    _pages = PageController(initialPage: context.read<NavCubit>().state);
    WidgetsBinding.instance.addObserver(this);
    final notifications = context.read<AppDependencies>().notifications;
    _taps = notifications.taps.listen(_open);
    final launch = notifications.takeLaunchTarget();
    if (launch != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(launch));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in the app (e.g. the next morning): catch up an overdue
    // reflection if the scheduler missed it. Throttled in the cubit.
    if (state == AppLifecycleState.resumed) {
      context.read<InsightCubit>().syncWithServer();
      // Home has no pull-to-refresh: a new day's quote arrives this way.
      context.read<QuoteCubit>().refreshIfExpired();
    }
  }

  /// A tapped notification opens the tab it is about. Screens and sheets
  /// open on top are closed first so the tab is actually in view (an open
  /// journal editor keeps its writing as a draft).
  void _open(NotificationTarget target) {
    if (!mounted) return;
    AppRouter.popToRoot(context);
    final nav = context.read<NavCubit>();
    switch (target) {
      case NotificationTarget.journal:
        nav.goTo(NavCubit.journal);
      case NotificationTarget.mood:
        nav.goTo(NavCubit.mood);
      case NotificationTarget.home:
        nav.goTo(NavCubit.home);
    }
  }

  static const _sections = <Widget>[
    HomeScreen(),
    JournalListScreen(),
    MoodScreen(),
    ChatScreen(),
    ProfileScreen(),
  ];

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taps?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// How much of Home is on screen (1 on Home, 0 one tab away), so the Alex
  /// shortcut fades out with Home as it's swiped away.
  double _homeVisibility(int index) {
    final page = _pages.hasClients && _pages.position.haveDimensions
        ? _pages.page ?? index.toDouble()
        : index.toDouble();
    return (1 - (page - NavCubit.home).abs()).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    return BlocBuilder<NavCubit, int>(
      builder: (context, index) {
        final showAlex = index == NavCubit.home && !keyboardOpen;
        return ShellNavigationScope(
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Stack(
              children: [
                TabPager(
                  controller: _pages,
                  // No swiping while typing: the keyboard is up and the
                  // drag is more likely meant for the text.
                  swipeEnabled: !keyboardOpen,
                  pages: _sections,
                ),
                // Floating shortcut to Alex, on Home only.
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !showAlex,
                    child: AnimatedBuilder(
                      animation: _pages,
                      builder: (context, child) => Opacity(
                        opacity: _homeVisibility(index),
                        child: child,
                      ),
                      child: AnimatedOpacity(
                        opacity: showAlex ? 1 : 0,
                        duration: AppMotion.medium,
                        curve: AppMotion.smooth,
                        child: FloatingAlexButton(
                          active: showAlex,
                          bottomReserved:
                              MediaQuery.of(context).padding.bottom +
                              AppSpacing.navBarReserve,
                          onPressed: () =>
                              context.read<NavCubit>().goTo(NavCubit.companion),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: keyboardOpen,
                    child: AnimatedSlide(
                      offset: keyboardOpen ? const Offset(0, 1.6) : Offset.zero,
                      duration: AppMotion.medium,
                      curve: AppMotion.smooth,
                      child: AnimatedOpacity(
                        opacity: keyboardOpen ? 0 : 1,
                        duration: AppMotion.fast,
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: SolaceNavBar(
                              index: index,
                              onSelect: context.read<NavCubit>().goTo,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
