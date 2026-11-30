import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/core.dart';
import '../../shared/shared.dart';
import '../ai_companion/ui/chat_screen.dart';
import '../home/ui/home_screen.dart';
import '../journal/ui/journal_list_screen.dart';
import '../mood_tracking/ui/mood_screen.dart';
import '../profile/ui/profile_screen.dart';
import 'nav_cubit.dart';

/// Tabs + floating glass navigation bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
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

  static const _pages = <Widget>[
    HomeScreen(),
    JournalListScreen(),
    MoodScreen(),
    ChatScreen(),
    ProfileScreen(),
  ];

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    return BlocConsumer<NavCubit, int>(
      listener: (context, _) => _fade.forward(from: 0),
      builder: (context, index) {
        return Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              FadeTransition(
                opacity: _opacity,
                child: IndexedStack(index: index, children: _pages),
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
                          child: _NavBar(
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
        );
      },
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = <_NavItem>[
    _NavItem('Home', Icons.home_rounded),
    _NavItem('Journal', Icons.menu_book_rounded),
    _NavItem('Mood', Icons.mood_rounded),
    _NavItem('Talk', Icons.chat_bubble_rounded),
    _NavItem('You', Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 30,
            spreadRadius: -4,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: GlassPanel(
        radius: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < _items.length; i++)
              _NavButton(
                item: _items[i],
                selected: i == index,
                onTap: () => onSelect(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.accentText : p.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: PressableScale(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: AppMotion.medium,
          curve: AppMotion.smooth,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 14 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? p.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon, size: 24, color: color),
              AnimatedSize(
                duration: AppMotion.medium,
                curve: AppMotion.smooth,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          item.label,
                          style: context.text.labelMedium?.copyWith(
                            color: color,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
