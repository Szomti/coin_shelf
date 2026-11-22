import 'package:bcrypt/bcrypt.dart';

/// Hashes and verifies passwords with bcrypt.
class PasswordHasher {
  /// Creates a hasher. [cost] is the bcrypt log-rounds (12 in production;
  /// tests use a smaller value to stay fast).
  const PasswordHasher({this.cost = 12});

  /// bcrypt cost factor.
  final int cost;

  /// Returns a salted bcrypt hash of [password].
  String hash(String password) =>
      BCrypt.hashpw(password, BCrypt.gensalt(logRounds: cost));

  /// Whether [password] matches [hash].
  ///
  /// Malformed hashes never match.
  bool verify(String password, String hash) {
    try {
      return BCrypt.checkpw(password, hash);
    } on Object {
      return false;
    }
  }
}
