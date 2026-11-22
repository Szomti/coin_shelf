import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

/// Issues and verifies JWT access tokens (HS256, claim `sub` = user id).
class TokenService {
  /// Creates a service that signs tokens with the given secret.
  ///
  /// [now] is injectable for tests.
  TokenService(
    this._secret, {
    this.lifetime = const Duration(days: 7),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final String _secret;
  final DateTime Function() _now;

  /// How long a token stays valid.
  final Duration lifetime;

  /// Creates a signed token for [userId].
  String issue(int userId) {
    final issuedAt = _now().millisecondsSinceEpoch ~/ 1000;
    final jwt = JWT({
      'iat': issuedAt,
      'exp': issuedAt + lifetime.inSeconds,
    }, subject: '$userId');
    return jwt.sign(SecretKey(_secret), noIssueAt: true);
  }

  /// Returns the user id from a valid [token], or `null` when the token is
  /// malformed, badly signed or expired.
  int? verify(String token) {
    try {
      final jwt = JWT.verify(
        token,
        SecretKey(_secret),
        checkExpiresIn: false, // checked below against the injectable clock
      );
      final payload = jwt.payload as Map;
      final exp = payload['exp'];
      if (exp is! int || exp <= _now().millisecondsSinceEpoch ~/ 1000) {
        return null;
      }
      return int.tryParse(jwt.subject ?? '');
    } on JWTException {
      return null;
    }
  }
}
