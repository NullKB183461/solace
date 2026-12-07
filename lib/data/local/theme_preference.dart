import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Appearance choice (light, dark or system), kept on this device so
/// the app opens in it straight away, splash screen included, before anyone
/// signs in and before settings load from the cloud. It is not personal
/// data and stays after sign-out, like any other device preference.
///
/// It is also passed to Android, which draws the launch screen before the
/// app runs: on Android 13+ the launch screen then follows this choice from
/// the next start; older versions follow the system theme.
class ThemePreference {
  static const _key = 'theme_mode';
  static const _launchTheme = MethodChannel('solace/launch_theme');

  /// The saved choice, or [ThemeMode.system] if there is none.
  static Future<ThemeMode> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return parse(prefs.getString(_key));
    } catch (e) {
      debugPrint('Could not read the theme preference (${e.runtimeType})');
      return ThemeMode.system;
    }
  }

  static Future<void> save(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (e) {
      debugPrint('Could not keep the theme preference (${e.runtimeType})');
    }
    try {
      await _launchTheme.invokeMethod<void>('set', {'mode': mode.name});
    } on MissingPluginException {
      // Not Android (or a test): there is no launch theme to update.
    } catch (e) {
      debugPrint('Could not update the launch screen (${e.runtimeType})');
    }
  }

  static ThemeMode parse(String? name) => ThemeMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => ThemeMode.system,
  );
}
