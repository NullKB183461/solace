/// Central place for environment and behaviour settings.
/// Swap [useMockData] (and the wiring in `core/di/app_dependencies.dart`)
/// when a real backend becomes available.
enum AppEnvironment { development, production }

class AppConfig {
  static const appName = 'Solace';
  static const version = '1.0.0';
  static const environment = AppEnvironment.development;

  /// Future backend base URL. Pass it with:
  /// flutter run --dart-define=SOLACE_API_URL=https://api.example.com
  static const apiBaseUrl = String.fromEnvironment('SOLACE_API_URL');

  static const useMockData = true;

  /// Demo account for the mock auth repository. Remove when a backend exists.
  static const demoEmail = 'demo@solace.app';
  static const demoPassword = 'solace123';

  /// Simulated network delays so loading states are visible.
  static const mockLatency = Duration(milliseconds: 900);
  static const mockAiLatency = Duration(milliseconds: 1900);

  /// Words that fill the daily journaling ring.
  static const dailyWordGoal = 100;
}
