import 'package:flutter/material.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';

class NavDestination {
  const NavDestination(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The floating glass navigation bar. The selected tab is a tinted pill
/// with its icon and label; the others show their icon (long-press for the
/// name; screen readers always hear it). Every item is at least 48x48.
///
/// On narrow screens or with large text, the selected label is left out
/// rather than overflowing; the pill still marks the selection.
class SolaceNavBar extends StatelessWidget {
  const SolaceNavBar({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const destinations = <NavDestination>[
    NavDestination('Home', Icons.home_rounded),
    NavDestination('Journal', Icons.menu_book_rounded),
    NavDestination('Mood', Icons.mood_rounded),
    NavDestination('Talk', Icons.chat_bubble_rounded),
    NavDestination('You', Icons.person_rounded),
  ];

  static const _barPadding = 10.0;
  static const _iconSize = 24.0;
  static const _itemPadding = 12.0;
  static const _selectedPadding = 14.0;
  static const _labelGap = 8.0;
  static const _minTarget = 48.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final labelStyle = context.text.labelMedium;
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
        padding: const EdgeInsets.symmetric(
          horizontal: _barPadding,
          vertical: 6,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final showLabel = _labelFits(
              context,
              destinations[index].label,
              labelStyle,
              box.maxWidth,
            );
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < destinations.length; i++)
                  _NavButton(
                    item: destinations[i],
                    selected: i == index,
                    showLabel: showLabel,
                    labelStyle: labelStyle,
                    onTap: () => onSelect(i),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Whether the selected item can show its label without overflowing.
  static bool _labelFits(
    BuildContext context,
    String label,
    TextStyle? style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final selected =
        _selectedPadding * 2 + _iconSize + _labelGap + painter.width;
    final others = (destinations.length - 1) * _minTarget;
    painter.dispose();
    return selected + others <= width;
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.showLabel,
    required this.labelStyle,
    required this.onTap,
  });

  final NavDestination item;
  final bool selected;
  final bool showLabel;
  final TextStyle? labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.accentText : p.textSecondary;
    final withLabel = selected && showLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: PressableScale(
          onTap: onTap,
          scale: 0.94,
          // The transparent margin is part of the touch target, so each
          // item is at least 48dp tall without making the bar bigger.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: AnimatedContainer(
              duration: AppMotion.medium,
              curve: AppMotion.smooth,
              constraints: const BoxConstraints(
                minWidth: SolaceNavBar._minTarget,
                minHeight: 44,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: withLabel
                    ? SolaceNavBar._selectedPadding
                    : SolaceNavBar._itemPadding,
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
                  Icon(item.icon, size: SolaceNavBar._iconSize, color: color),
                  AnimatedSize(
                    duration: AppMotion.medium,
                    curve: AppMotion.smooth,
                    child: withLabel
                        ? Padding(
                            padding: const EdgeInsets.only(
                              left: SolaceNavBar._labelGap,
                            ),
                            child: Text(
                              item.label,
                              maxLines: 1,
                              style: labelStyle?.copyWith(color: color),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
