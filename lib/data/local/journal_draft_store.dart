import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/journal_draft.dart';

/// Keeps unsaved journal writing on this device, separately for each
/// signed-in user, so it survives leaving the editor, app restarts and
/// failed saves. Nothing here is sent anywhere.
///
/// Errors are swallowed (and logged without content): a draft is a safety
/// net and must never break writing or saving.
class JournalDraftStore {
  JournalDraftStore({required this._userId});

  final String? Function() _userId;

  static const _root = 'journal_draft';

  /// The signed-in user, captured before an action that signs them out
  /// (for example account deletion).
  String? get currentUserId => _userId();

  String? _prefix([String? userId]) {
    final uid = userId ?? _userId();
    return uid == null ? null : '$_root.$uid.';
  }

  Future<List<JournalDraft>> all() async {
    final prefix = _prefix();
    if (prefix == null) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final drafts = <JournalDraft>[];
      for (final k in prefs.getKeys().where((k) => k.startsWith(prefix))) {
        final d = _decode(prefs.getString(k));
        if (d != null) drafts.add(d);
      }
      drafts.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return drafts;
    } catch (e) {
      debugPrint('Could not read journal drafts (${e.runtimeType})');
      return const [];
    }
  }

  Future<JournalDraft?> read(String key) async {
    final prefix = _prefix();
    if (prefix == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decode(prefs.getString('$prefix$key'));
    } catch (e) {
      debugPrint('Could not read a journal draft (${e.runtimeType})');
      return null;
    }
  }

  /// Returns false when the draft could not be kept.
  Future<bool> write(JournalDraft draft) async {
    final prefix = _prefix();
    if (prefix == null) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        '$prefix${draft.key}',
        jsonEncode(draft.toJson()),
      );
    } catch (e) {
      debugPrint('Could not keep a journal draft (${e.runtimeType})');
      return false;
    }
  }

  Future<void> remove(String key) async {
    final prefix = _prefix();
    if (prefix == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$prefix$key');
    } catch (e) {
      debugPrint('Could not remove a journal draft (${e.runtimeType})');
    }
  }

  /// Removes every draft of [userId] (default: the signed-in user).
  Future<void> clear({String? userId}) async {
    final prefix = _prefix(userId);
    if (prefix == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (e) {
      debugPrint('Could not clear journal drafts (${e.runtimeType})');
    }
  }

  static JournalDraft? _decode(String? raw) {
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      return JournalDraft.fromJson(json.cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }
}
