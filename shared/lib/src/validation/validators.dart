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

/// Largest quantity of one collection entry.
const maxQuantity = 9999;

/// Largest price of one entry: 1 000 000 zł in grosze.
const maxPriceMinor = 100000000;

/// Longest note.
const maxNotesLength = 500;

/// Error for a quantity already parsed to a number (`null` = valid).
String? quantityError(int? quantity) {
  if (quantity == null) return 'Quantity is required.';
  if (quantity < 1 || quantity > maxQuantity) {
    return 'Quantity must be between 1 and $maxQuantity.';
  }
  return null;
}

/// Validates quantity typed in a form.
String? validateQuantity(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Quantity is required.';
  final n = int.tryParse(text);
  return n == null ? 'Enter a whole number.' : quantityError(n);
}

/// Error for a price in grosze (`null` = valid).
String? priceMinorError(int? minor) =>
    minor != null && (minor < 0 || minor > maxPriceMinor)
    ? 'Price must be between 0 and ${maxPriceMinor ~/ 100} PLN.'
    : null;

/// Parses a price typed as `12`, `12.5` or `12,50` into grosze; `null` when
/// the text is not a price with at most two decimal places.
int? parsePriceToMinor(String text) {
  final match = RegExp(r'^(\d{1,9})(?:[.,](\d{1,2}))?$')
      .firstMatch(text.trim());
  if (match == null) return null;
  final zloty = int.parse(match[1]!);
  final grosze = int.parse((match[2] ?? '').padRight(2, '0'));
  return zloty * 100 + grosze;
}

/// Validates a price typed in a form (empty is allowed: the price is optional).
String? validatePrice(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  final minor = parsePriceToMinor(text);
  if (minor == null) return 'Enter an amount like 12.50.';
  return priceMinorError(minor);
}

/// Error for a note (`null` = valid or empty).
String? notesError(String? notes) =>
    notes != null && notes.length > maxNotesLength
    ? 'Note must be at most $maxNotesLength characters.'
    : null;

/// Validates a note typed in a form.
String? validateNotes(String? value) => notesError(value);
