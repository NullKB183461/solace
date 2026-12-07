import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../nav_cubit.dart';

/// The main sections side by side, so a horizontal swipe moves to the next
/// or previous one in tab order.
///
/// [NavCubit] stays the single source of truth. The navigation bar, Android
/// back, notification taps and the Alex shortcut change it and the pager
/// follows; a swipe changes it too, so the bar's indicator always matches
/// the section on screen.
///
/// * Swipes slide between neighbours. Other changes (a tap on the bar, back,
///   a notification) jump straight to the tab with the shell's soft fade,
///   as before, so far-apart tabs don't scroll past the ones in between.
/// * Each page is kept alive once built, so scroll positions, typed text,
///   filters and the conversation with Alex survive moving between tabs.
/// * Horizontal gestures inside a page (chip rows, swipe-to-delete, the mood
///   calendar, sliders) take priority over the page swipe, and vertical
///   scrolling is unaffected. Set [swipeEnabled] to false to turn swiping
///   off, e.g. while the keyboard is open.
class TabPager extends StatefulWidget {
  const TabPager({
    super.key,
    required this.controller,
    required this.pages,
    this.swipeEnabled = true,
  });

  /// Owned by the caller, which can also listen to it (e.g. to fade
  /// something in step with the swipe).
  final PageController controller;
  final List<Widget> pages;
  final bool swipeEnabled;

  @override
  State<TabPager> createState() => _TabPagerState();
}

class _TabPagerState extends State<TabPager>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
    value: 1,
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 0.3,
    end: 1,
  ).animate(CurvedAnimation(parent: _fade, curve: Curves.easeOut));

  /// The tab a swipe just moved to. Its NavCubit change is already on
  /// screen, so it needs no jump or fade.
  int? _swipedTo;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    final nav = context.read<NavCubit>();
    if (nav.state == page) return;
    _swipedTo = page;
    nav.goTo(page);
  }

  void _onNavChanged(BuildContext context, int index) {
    final fromSwipe = _swipedTo == index;
    _swipedTo = null;
    final pages = widget.controller;
    if (fromSwipe || !pages.hasClients) return;
    if (pages.page?.round() == index) return;
    pages.jumpToPage(index);
    if (!MediaQuery.disableAnimationsOf(context)) _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<NavCubit, int>(
      listener: _onNavChanged,
      child: FadeTransition(
        opacity: _opacity,
        child: PageView(
          controller: widget.controller,
          // null keeps the platform's own page physics (bouncing on iOS).
          physics: widget.swipeEnabled
              ? null
              : const NeverScrollableScrollPhysics(),
          onPageChanged: _onPageChanged,
          children: [for (final page in widget.pages) _KeepAlive(child: page)],
        ),
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
