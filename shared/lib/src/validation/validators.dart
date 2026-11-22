import 'dart:convert';

/// Validation rules shared by the backend and the Flutter app.
///
/// Every function returns `null` when the value is valid or an English error
/// message otherwise, so they can be passed directly as a `validator:` of a
/// Flutter `TextFormField`.

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// Longest accepted email (the practical limit of the address format).
const maxEmailLength = 254;

/// bcrypt only uses the first 72 bytes of a password, so longer ones are
/// rejected instead of being silently truncated.
const maxPasswordBytes = 72;

/// Minimum password length.
const minPasswordLength = 8;

/// Validates an email address.
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Email is required.';
  if (email.length > maxEmailLength || !_emailPattern.hasMatch(email)) {
    return 'Enter a valid email address.';
  }
  return null;
}

/// Validates a new password: at least 8 characters with a letter and a digit.
String? validatePassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Password is required.';
  if (password.length < minPasswordLength) {
    return 'Password must be at least $minPasswordLength characters.';
  }
  if (utf8.encode(password).length > maxPasswordBytes) {
    return 'Password is too long.';
  }
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(password) ||
      !RegExp(r'\d').hasMatch(password)) {
    return 'Password must contain a letter and a digit.';
  }
  return null;
}

/// Validates a password on login (only presence; the rules apply on sign-up).
String? validateLoginPassword(String? value) =>
    (value == null || value.isEmpty) ? 'Password is required.' : null;

/// Validates the display name: 2–40 characters.
String? validateDisplayName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Name is required.';
  if (name.length < 2 || name.length > 40) {
    return 'Name must be 2–40 characters.';
  }
  return null;
}
