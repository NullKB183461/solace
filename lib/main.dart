import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';
import 'data/local/signed_out_cleanup.dart';
import 'data/local/theme_preference.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final dependencies = AppDependencies.firebase();
  // Before anything reads Firestore: drop the offline copy of a signed-out
  // user's data.
  await SignedOutCleanup.runAtStartup(
    signedIn: await FirebaseAuth.instance.authStateChanges().first != null,
    clearOfflineCopy: FirebaseFirestore.instance.clearPersistence,
  );
  await dependencies.notifications.init();
  // Open in the last chosen theme, splash included, with no light flash.
  final themeMode = await ThemePreference.load();
  runApp(SolaceApp(dependencies: dependencies, initialThemeMode: themeMode));
}
