/// Central place for app-wide, non-secret settings.
///
/// The app holds NO private API keys. API Ninjas and both Groq models are
/// called only by Cloud Functions, which read their keys from Secret Manager
/// (or the git-ignored root `.env` when running in the emulator).
class AppConfig {
  static const appName = 'Solace';
  static const version = '1.0.0';

  /// Must match the region the Cloud Functions are deployed to.
  static const functionsRegion = 'us-central1';

  /// Point the app at the local Firebase emulators:
  /// flutter run --dart-define=USE_FIREBASE_EMULATORS=true
  /// (Android emulator reaches the host machine at 10.0.2.2.)
  static const useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static const emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  /// Standalone backend (Vercel / local Express) used instead of Cloud
  /// Functions, e.g. on the free Spark plan:
  /// flutter run --dart-define=API_BASE_URL=https://your-app.vercel.app
  /// Empty means Cloud Functions (or the Functions emulator).
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Words that fill the daily journaling ring.
  static const dailyWordGoal = 100;
}
