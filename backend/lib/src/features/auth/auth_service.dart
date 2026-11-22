import 'package:shared/shared.dart';

import '../../core/http/api_exception.dart';
import 'login_limiter.dart';
import 'password_hasher.dart';
import 'token_service.dart';
import 'user_repository.dart';

/// Registration, login and identity lookup.
class AuthService {
  /// Creates the service.
  AuthService(this._users, this._hasher, this._tokens, this._limiter);

  final UserRepository _users;
  final PasswordHasher _hasher;
  final TokenService _tokens;
  final LoginLimiter _limiter;

  /// Same message for a wrong email and a wrong password, so the API does not
  /// reveal which emails are registered.
  static const _badCredentials = 'Invalid email or password';

  // Hash compared against when the email is unknown, so both failure paths
  // cost about the same time.
  late final String _dummyHash = _hasher.hash('not-a-real-password');

  /// Creates an account and signs the user in.
  ///
  /// Throws [ValidationException] (400) with errors of all invalid fields and
  /// [ConflictException] (409) when the email is already registered.
  Future<AuthResponse> register(RegisterRequest request) async {
    final errors = <String, String>{
      'email': ?validateEmail(request.email),
      'password': ?validatePassword(request.password),
      'displayName': ?validateDisplayName(request.displayName),
    };
    if (errors.isNotEmpty) throw ValidationException(errors);

    try {
      final user = await _users.create(
        email: request.email.trim(),
        passwordHash: _hasher.hash(request.password),
        displayName: request.displayName.trim(),
      );
      return AuthResponse(token: _tokens.issue(user.id), user: user);
    } on DuplicateEmailException {
      throw const ConflictException('Email is already registered');
    }
  }

  /// Signs in. [clientId] (the caller's IP) is part of the rate-limit key.
  ///
  /// Throws 400 for missing fields, 429 after too many attempts and 401 for
  /// wrong credentials.
  Future<AuthResponse> login(LoginRequest request, String clientId) async {
    final errors = <String, String>{
      'email': ?(request.email.trim().isEmpty ? 'Email is required.' : null),
      'password': ?validateLoginPassword(request.password),
    };
    if (errors.isNotEmpty) throw ValidationException(errors);

    final key = '$clientId|${request.email.trim().toLowerCase()}';
    if (!_limiter.tryAcquire(key)) throw const TooManyRequestsException();

    final record = await _users.findByEmail(request.email.trim());
    final ok = _hasher.verify(
      request.password,
      record?.passwordHash ?? _dummyHash,
    );
    if (record == null || !ok) {
      throw const UnauthorizedException(_badCredentials);
    }
    _limiter.reset(key);
    return AuthResponse(
      token: _tokens.issue(record.user.id),
      user: record.user,
    );
  }

  /// Returns the user with [userId] or throws 401 (e.g. the account was
  /// deleted after the token was issued).
  Future<User> me(int userId) async {
    final user = await _users.findById(userId);
    if (user == null) throw const UnauthorizedException();
    return user;
  }
}
