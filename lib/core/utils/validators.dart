/// Form validators. Each returns an error message, or null when valid.
class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? requiredField(String? value, [String field = 'This field']) {
    if (value == null || value.trim().isEmpty) return '$field is required';
    return null;
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please tell us what to call you';
    if (v.length < 2) return 'That name is a little short';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter your email';
    if (!_email.hasMatch(v)) return "That email doesn't look right";
    return null;
  }

  static String? passwordRequired(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your password';
    return null;
  }

  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Please choose a password';
    final check = PasswordCheck(v);
    if (!check.longEnough) {
      return 'Use at least ${PasswordCheck.minLength} characters';
    }
    if (!check.notTooLong) {
      return 'Use ${PasswordCheck.maxLength} characters or fewer';
    }
    if (!check.lettersAndNumbers) return 'Mix letters and numbers';
    return null;
  }

  static String? Function(String?) matches(String Function() other) {
    return (value) => value == other() ? null : "Passwords don't match";
  }
}

/// Solace's rules for a new password, shared by [Validators.newPassword] and
/// the live checklist on sign-up so the two never disagree.
///
/// Firebase Auth (the backend) accepts 6 to 4,096 characters with no other
/// rules; these are stricter, never looser. Symbols and extra length are
/// suggestions that raise [strength], not requirements.
class PasswordCheck {
  const PasswordCheck(this.value);

  final String value;

  static const minLength = 8;

  /// Firebase Auth's own limit.
  static const maxLength = 4096;

  /// Length suggested for a stronger password.
  static const strongLength = 12;

  /// Shown as examples. Any symbol counts.
  static const exampleSymbols = ['!', '@', '#', r'$', '%', '&'];

  static final _letter = RegExp(r'[A-Za-z]');
  static final _digit = RegExp(r'\d');
  static final _symbol = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);

  bool get longEnough => value.length >= minLength;
  bool get notTooLong => value.length <= maxLength;
  bool get lettersAndNumbers =>
      _letter.hasMatch(value) && _digit.hasMatch(value);
  bool get hasSymbol => _symbol.hasMatch(value);
  bool get long => value.length >= strongLength;

  /// Everything required is there (what [Validators.newPassword] checks).
  bool get meetsRules => longEnough && notTooLong && lettersAndNumbers;

  /// 0 empty, 1 too weak (a rule isn't met yet), 2 okay, 3 strong,
  /// 4 very strong (a symbol and 12 or more characters).
  int get strength {
    if (value.isEmpty) return 0;
    if (!meetsRules) return 1;
    return 2 + (hasSymbol ? 1 : 0) + (long ? 1 : 0);
  }
}
