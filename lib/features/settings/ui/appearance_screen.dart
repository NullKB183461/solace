import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/settings_cubit.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Appearance',
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) {
          final cubit = context.read<SettingsCubit>();
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              24 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              Text(
                'Choose how Solace looks. The change applies right away.',
                style: context.text.bodyMedium?.copyWith(
                  color: context.palette.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              _ThemeOption(
                mode: ThemeMode.system,
                title: 'Match my device',
                subtitle: 'Switches between light and dark automatically',
                selected: s.themeMode == ThemeMode.system,
                onTap: () => cubit.setThemeMode(ThemeMode.system),
              ),
              const SizedBox(height: 12),
              _ThemeOption(
                mode: ThemeMode.light,
                title: 'Soft light',
                subtitle: 'Warm ivory and lavender, like morning',
                selected: s.themeMode == ThemeMode.light,
                onTap: () => cubit.setThemeMode(ThemeMode.light),
              ),
              const SizedBox(height: 12),
              _ThemeOption(
                mode: ThemeMode.dark,
                title: 'Night sky',
                subtitle: 'Deep plum and gentle stars, easy on the eyes',
                selected: s.themeMode == ThemeMode.dark,
                onTap: () => cubit.setThemeMode(ThemeMode.dark),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;

    const lightSwatch = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [SolaceColors.lavender, SolaceColors.cream],
    );
    const darkSwatch = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1B1730), Color(0xFF2D2644)],
    );

    Widget swatch() {
      if (mode == ThemeMode.system) {
        return Row(
          children: [
            Expanded(
              child: Container(
                decoration: const BoxDecoration(gradient: lightSwatch),
              ),
            ),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(gradient: darkSwatch),
              ),
            ),
          ],
        );
      }
      return Container(
        decoration: BoxDecoration(
          gradient: mode == ThemeMode.dark ? darkSwatch : lightSwatch,
        ),
        child: Center(
          child: Icon(
            mode == ThemeMode.dark
                ? Icons.nightlight_round
                : Icons.wb_sunny_rounded,
            size: 20,
            color: mode == ThemeMode.dark
                ? SolaceColors.moonGlow
                : SolaceColors.softGold,
          ),
        ),
      );
    }

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(width: 72, height: 52, child: swatch()),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                Text(subtitle, style: text.bodySmall),
              ],
            ),
          ),
          AnimatedContainer(
            duration: AppMotion.medium,
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? p.primary : Colors.transparent,
              border: Border.all(
                color: selected ? p.primary : p.border,
                width: 1.5,
              ),
            ),
            child: selected
                ? Icon(Icons.check_rounded, size: 17, color: p.textOnPrimary)
                : null,
          ),
        ],
      ),
    );
  }
}
