import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/backend/backend_callable.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import 'firebase_session.dart';

/// Firebase Authentication (email + password) with the profile stored at
/// users/{uid}. The Firebase uid is the single source of identity.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._session, this._functions);

  final FirebaseSession _session;
  final FirebaseFunctions _functions;

  FirebaseAuth get _auth => _session.auth;

  @override
  Future<AppUser?> currentUser() async {
    // The first event reflects the persisted session (or null).
    final user = await _auth.authStateChanges().first;
    if (user == null) return null;
    try {
      return await _ensureProfile(user);
    } on FirebaseException {
      // Offline on a cold start: fall back to what Auth knows.
      return _fromAuth(user);
    }
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return await _ensureProfile(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
    } on FirebaseException catch (_) {
      throw const AuthException(
        "You're signed in, but your profile couldn't load. Check your connection.",
      );
    }
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(name.trim());
      return await _ensureProfile(user, name: name.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Never reveal whether an account exists for this email.
      if (e.code == 'user-not-found') return;
      throw AuthException(_message(e));
    }
  }

  @override
  Future<AppUser> updateProfile({String? name, String? bio}) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException('You are signed out.');
    final current = await _ensureProfile(user);
    final next = current.copyWith(name: name, bio: bio);
    try {
      await FirebaseSession.commit(
        _session.userDoc.update({
          'name': next.name,
          'bio': next.bio,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
      if (name != null) await user.updateDisplayName(name);
      return next;
    } on FirebaseException {
      throw const AuthException('Could not save your profile.');
    }
  }

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AuthException('You are signed out.');
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: current),
      );
      await user.updatePassword(next);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw const AuthException('Your current password is incorrect.');
      }
      throw AuthException(_message(e));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException('You are signed out.');
    // Firebase only deletes accounts after a recent sign-in. Check first so
    // we never wipe data and then fail to remove the account.
    final lastSignIn = user.metadata.lastSignInTime;
    if (lastSignIn == null ||
        DateTime.now().difference(lastSignIn) > const Duration(minutes: 4)) {
      throw const AuthException(
        'For your security, please sign out and sign back in, then delete your account.',
      );
    }
    try {
      await _functions.backendCallable('deleteMyData').call<Object?>({
        'scope': 'account',
      });
      await user.delete();
    } on FirebaseFunctionsException {
      throw const AuthException(
        "We couldn't delete your data. Check your connection and try again.",
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
    }
  }

  /// Loads users/{uid}, creating it on first sign-in, and keeps the UTC
  /// offset current (used to schedule the daily analysis in local time).
  Future<AppUser> _ensureProfile(User user, {String? name}) async {
    final ref = _session.db.collection('users').doc(user.uid);
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    final snap = await ref.get();
    final data = snap.data();
    if (data == null) {
      final profile = <String, Object?>{
        'name': (name ?? user.displayName ?? _nameFromEmail(user.email))
            .trim(),
        'email': user.email ?? '',
        'bio': '',
        'joinedAt': Timestamp.fromDate(
          user.metadata.creationTime ?? DateTime.now(),
        ),
        'updatedAt': FieldValue.serverTimestamp(),
        'utcOffsetMinutes': offset,
      };
      await FirebaseSession.commit(ref.set(profile));
      return AppUser(
        id: user.uid,
        name: profile['name']! as String,
        email: user.email ?? '',
        joinedAt: user.metadata.creationTime ?? DateTime.now(),
      );
    }
    if (data['utcOffsetMinutes'] != offset) {
      await FirebaseSession.commit(
        ref.update({
          'utcOffsetMinutes': offset,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
    }
    return AppUser(
      id: user.uid,
      name: (data['name'] as String?) ?? user.displayName ?? '',
      email: user.email ?? (data['email'] as String? ?? ''),
      joinedAt:
          readDate(data['joinedAt']) ??
          user.metadata.creationTime ??
          DateTime.now(),
      bio: (data['bio'] as String?) ?? '',
    );
  }

  AppUser _fromAuth(User user) => AppUser(
    id: user.uid,
    name: user.displayName ?? _nameFromEmail(user.email),
    email: user.email ?? '',
    joinedAt: user.metadata.creationTime ?? DateTime.now(),
  );

  static String _nameFromEmail(String? email) {
    final local = (email ?? '').split('@').first;
    return local.isEmpty ? 'Friend' : local;
  }

  static String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return "That email doesn't look right.";
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with that email already exists. Try signing in.';
      case 'weak-password':
        return 'Please choose a stronger password.';
      case 'network-request-failed':
        return "You seem to be offline. Check your connection and try again.";
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'operation-not-allowed':
        return 'Email sign-in is not enabled for this app yet.';
      case 'requires-recent-login':
        return 'For your security, please sign out and sign back in first.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
