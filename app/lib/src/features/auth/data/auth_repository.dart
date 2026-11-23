import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_providers.dart';

/// Calls the auth endpoints (`/auth/*`).
class AuthRepository {
  /// Creates a repository that sends its requests through the given client.
  AuthRepository(this._api);

  final ApiClient _api;

  /// Registers a user and returns the token with the new user.
  ///
  /// Throws [ApiException] with 400 (invalid fields) or 409 (email taken).
  Future<AuthResponse> register(RegisterRequest request) async {
    final json = await _api.post('/auth/register', body: request.toJson());
    return AuthResponse.fromJson((json as Map).cast<String, Object?>());
  }

  /// Signs in and returns the token with the user.
  ///
  /// Throws [ApiException] with 400, 401 (wrong credentials) or 429 (too many
  /// attempts).
  Future<AuthResponse> login(LoginRequest request) async {
    final json = await _api.post('/auth/login', body: request.toJson());
    return AuthResponse.fromJson((json as Map).cast<String, Object?>());
  }

  /// Loads the user the current token belongs to; a 401 signs the app out.
  Future<User> me() async {
    final json = await _api.get('/auth/me');
    return User.fromJson((json as Map).cast<String, Object?>());
  }
}

/// Provides the [AuthRepository].
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);
