import '../models/app_user.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class AuthRepository {
  Future<AppUser?> currentUser();
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  });
  Future<void> sendPasswordReset(String email);
  Future<AppUser> updateProfile({String? name, String? bio});
  Future<void> changePassword({required String current, required String next});
  Future<void> signOut();

  /// Checks the password again (a fresh sign-in), as required before
  /// deleting data or the account. Throws [AuthException] if it's wrong.
  Future<void> confirmPassword(String password);

  /// Deletes every piece of the user's data and then the account itself.
  /// Checks [password] first.
  Future<void> deleteAccount({required String password});

  /// Whether every change made on this device has reached the server,
  /// waiting up to [timeout]. False means some changes exist only here.
  Future<bool> waitForSync({Duration timeout = const Duration(seconds: 3)});
}
