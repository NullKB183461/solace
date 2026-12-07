import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/data.dart';

class AuthState {
  const AuthState({this.user, this.ready = false});

  final AppUser? user;

  /// False until the saved session has been checked.
  final bool ready;

  bool get isAuthenticated => user != null;
}

/// Auth actions return an error message (or null on success) so forms can show
/// feedback without extra state.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository) : super(const AuthState()) {
    restore();
  }

  final AuthRepository _repository;

  Future<void> restore() async {
    try {
      final user = await _repository.currentUser();
      emit(AuthState(user: user, ready: true));
    } catch (_) {
      emit(const AuthState(ready: true));
    }
  }

  Future<String?> signIn(String email, String password) async {
    try {
      final user = await _repository.signIn(email: email, password: password);
      emit(AuthState(user: user, ready: true));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> register(String name, String email, String password) async {
    try {
      final user = await _repository.register(
        name: name,
        email: email,
        password: password,
      );
      emit(AuthState(user: user, ready: true));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await _repository.sendPasswordReset(email);
      return null;
    } catch (_) {
      return 'We could not send the link. Please try again.';
    }
  }

  Future<String?> updateProfile({String? name, String? bio}) async {
    try {
      final user = await _repository.updateProfile(name: name, bio: bio);
      emit(AuthState(user: user, ready: true));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not save your profile.';
    }
  }

  Future<String?> changePassword(String current, String next) async {
    try {
      await _repository.changePassword(current: current, next: next);
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not update your password.';
    }
  }

  Future<void> signOut() async {
    await _repository.signOut();
    emit(const AuthState(ready: true));
  }

  /// Returns an error message, or null when the account was deleted.
  Future<String?> deleteAccount(String password) async {
    try {
      await _repository.deleteAccount(password: password);
      emit(const AuthState(ready: true));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not delete your account. Please try again.';
    }
  }

  /// Checks the password again before a sensitive action. Returns an
  /// error message, or null when it was right.
  Future<String?> confirmPassword(String password) async {
    try {
      await _repository.confirmPassword(password);
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return "Couldn't check your password. Please try again.";
    }
  }

  /// False when some changes made on this device haven't synced yet.
  Future<bool> changesSynced() => _repository.waitForSync();
}
