import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Shared access to the signed-in user's Firestore area.
/// Every path is scoped to users/{uid}, matching the security rules.
class FirebaseSession {
  FirebaseSession(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  String get uid {
    final user = auth.currentUser;
    if (user == null) throw StateError('Not signed in');
    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> get userDoc =>
      db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> collection(String name) =>
      userDoc.collection(name);

  /// Awaits a write, but treats a slow acknowledgement as success: Firestore
  /// has already applied it to the local cache and will sync when online.
  /// Permission or validation errors still surface.
  static Future<void> commit(Future<void> write) async {
    try {
      await write.timeout(const Duration(seconds: 6));
    } on TimeoutException {
      // Queued offline; Firestore retries automatically.
    }
  }
}

DateTime? readDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value)?.toLocal();
  return null;
}
