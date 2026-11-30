import 'package:cloud_functions/cloud_functions.dart';

import '../constants/app_config.dart';

extension BackendCallable on FirebaseFunctions {
  /// The named backend function.
  ///
  /// With `API_BASE_URL` set, calls the standalone server at
  /// `<API_BASE_URL>/api/<name>`, which speaks the same callable protocol
  /// (ID token, `{data}` in, `{result}` / `{error}` out), so errors still
  /// arrive as [FirebaseFunctionsException]. Otherwise calls Cloud
  /// Functions (or the Functions emulator).
  HttpsCallable backendCallable(String name, {HttpsCallableOptions? options}) {
    final base = AppConfig.apiBaseUrl.trim();
    final opts = options ?? HttpsCallableOptions();
    if (base.isEmpty) return httpsCallable(name, options: opts);
    final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    return httpsCallableFromUri(Uri.parse('$root/api/$name'), options: opts);
  }
}
