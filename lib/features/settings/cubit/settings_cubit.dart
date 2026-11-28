import 'package:flutter/material.dart' show ThemeMode, TimeOfDay;
import 'package:flutter_bloc/flutter_bloc.dart';

class SettingsState {
  const SettingsState({
    this.onboardingDone = false,
    this.themeMode = ThemeMode.system,
    this.dailyReminder = true,
    this.reminderTime = const TimeOfDay(hour: 20, minute: 30),
    this.weeklySummary = true,
    this.gentleNudges = false,
    this.hidePreviews = false,
  });

  final bool onboardingDone;
  final ThemeMode themeMode;
  final bool dailyReminder;
  final TimeOfDay reminderTime;
  final bool weeklySummary;
  final bool gentleNudges;
  final bool hidePreviews;

  SettingsState copyWith({
    bool? onboardingDone,
    ThemeMode? themeMode,
    bool? dailyReminder,
    TimeOfDay? reminderTime,
    bool? weeklySummary,
    bool? gentleNudges,
    bool? hidePreviews,
  }) {
    return SettingsState(
      onboardingDone: onboardingDone ?? this.onboardingDone,
      themeMode: themeMode ?? this.themeMode,
      dailyReminder: dailyReminder ?? this.dailyReminder,
      reminderTime: reminderTime ?? this.reminderTime,
      weeklySummary: weeklySummary ?? this.weeklySummary,
      gentleNudges: gentleNudges ?? this.gentleNudges,
      hidePreviews: hidePreviews ?? this.hidePreviews,
    );
  }
}

/// Preferences live in memory for now. A later version can persist them
/// (shared_preferences or the backend) without changing the screens.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit() : super(const SettingsState());

  void completeOnboarding() => emit(state.copyWith(onboardingDone: true));
  void setThemeMode(ThemeMode mode) => emit(state.copyWith(themeMode: mode));
  void setDailyReminder(bool v) => emit(state.copyWith(dailyReminder: v));
  void setReminderTime(TimeOfDay t) => emit(state.copyWith(reminderTime: t));
  void setWeeklySummary(bool v) => emit(state.copyWith(weeklySummary: v));
  void setGentleNudges(bool v) => emit(state.copyWith(gentleNudges: v));
  void setHidePreviews(bool v) => emit(state.copyWith(hidePreviews: v));
}
