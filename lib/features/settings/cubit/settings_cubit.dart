import 'package:flutter/material.dart' show ThemeMode, TimeOfDay, ValueChanged;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/data.dart';

class SettingsState {
  const SettingsState({
    this.onboardingDone = false,
    this.themeMode = ThemeMode.system,
    // Opt-in: real notifications need the user's permission.
    this.dailyReminder = false,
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

  Map<String, Object?> toMap() => {
    'onboardingDone': onboardingDone,
    'themeMode': themeMode.name,
    'dailyReminder': dailyReminder,
    'reminderTime':
        '${reminderTime.hour.toString().padLeft(2, '0')}:${reminderTime.minute.toString().padLeft(2, '0')}',
    'weeklySummary': weeklySummary,
    'gentleNudges': gentleNudges,
    'hidePreviews': hidePreviews,
  };

  static SettingsState fromMap(Map<String, Object?> m, SettingsState base) {
    TimeOfDay? time;
    final raw = m['reminderTime'];
    if (raw is String && raw.contains(':')) {
      final parts = raw.split(':');
      final h = int.tryParse(parts[0]);
      final min = int.tryParse(parts[1]);
      if (h != null && min != null) time = TimeOfDay(hour: h, minute: min);
    }
    return base.copyWith(
      onboardingDone: m['onboardingDone'] as bool?,
      themeMode: ThemeMode.values
          .where((t) => t.name == m['themeMode'])
          .firstOrNull,
      dailyReminder: m['dailyReminder'] as bool?,
      reminderTime: time,
      weeklySummary: m['weeklySummary'] as bool?,
      gentleNudges: m['gentleNudges'] as bool?,
      hidePreviews: m['hidePreviews'] as bool?,
    );
  }
}

/// Preferences. Saved to users/{uid}/settings/preferences while signed in.
///
/// The theme also starts from [initialThemeMode] (this device's last choice)
/// and every change to it goes to [onThemeModeChanged], so the app opens in
/// the right theme before the cloud copy loads.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(
    this._repository, {
    ThemeMode initialThemeMode = ThemeMode.system,
    this.onThemeModeChanged,
  }) : super(SettingsState(themeMode: initialThemeMode));

  final SettingsRepository _repository;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  bool _signedIn = false;

  @override
  void onChange(Change<SettingsState> change) {
    super.onChange(change);
    final mode = change.nextState.themeMode;
    if (mode != change.currentState.themeMode) onThemeModeChanged?.call(mode);
  }

  /// Applies the signed-in user's saved preferences.
  Future<void> loadForUser() async {
    _signedIn = true;
    try {
      final saved = await _repository.load();
      if (saved != null) {
        emit(SettingsState.fromMap(saved, state));
      } else {
        await _repository.save(state.toMap());
      }
    } catch (_) {
      // Keep current in-memory preferences if they cannot be loaded.
    }
  }

  void signedOut() => _signedIn = false;

  void _update(SettingsState next) {
    emit(next);
    if (_signedIn) _repository.save(next.toMap()).catchError((_) {});
  }

  void completeOnboarding() => _update(state.copyWith(onboardingDone: true));
  void setThemeMode(ThemeMode mode) => _update(state.copyWith(themeMode: mode));
  void setDailyReminder(bool v) => _update(state.copyWith(dailyReminder: v));
  void setReminderTime(TimeOfDay t) => _update(state.copyWith(reminderTime: t));
  void setWeeklySummary(bool v) => _update(state.copyWith(weeklySummary: v));
  void setGentleNudges(bool v) => _update(state.copyWith(gentleNudges: v));
  void setHidePreviews(bool v) => _update(state.copyWith(hidePreviews: v));
}
