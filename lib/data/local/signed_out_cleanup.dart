import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Firestore keeps a copy of the signed-in user's journals, moods and chats
/// on the device so the app works offline. It can only be cleared before
/// Firestore starts, so signing out schedules it and the next app start
/// with nobody signed in clears it.
///
/// Unsaved journal drafts are separate (see JournalDraftStore): they stay
/// for when the same person signs back in, unless the account is deleted.
class SignedOutCleanup {
  static const _key = 'clear_offline_copy_on_next_start';

  static Future<void> schedule() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (e) {
      debugPrint(
        'Could not schedule clearing the offline copy (${e.runtimeType})',
      );
    }
  }

  /// Call at startup, before anything reads Firestore. Clears the offline
  /// copy if a sign-out asked for it and nobody is signed in now. Returns
  /// true if it was cleared.
  static Future<bool> runAtStartup({
    required bool signedIn,
    required Future<void> Function() clearOfflineCopy,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_key) != true || signedIn) return false;
      await clearOfflineCopy();
      await prefs.remove(_key);
      return true;
    } catch (e) {
      // Not fatal: it is tried again on the next start.
      debugPrint('Could not clear the offline copy (${e.runtimeType})');
      return false;
    }
  }
}
