/// Public data of a registered user (never contains the password hash).
class User {
  /// Creates a user.
  const User({
    required this.id,
    required this.email,
    required this.displayName,
  });

  /// Parses the JSON produced by [toJson].
  factory User.fromJson(Map<String, Object?> json) => User(
    id: json['id'] as int,
    email: json['email'] as String,
    displayName: json['displayName'] as String,
  );

  /// Database id.
  final int id;

  /// Login email (stored as typed, compared case-insensitively).
  final String email;

  /// Name shown in the UI.
  final String displayName;

  /// Serializes the user to JSON.
  Map<String, Object?> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
  };
}

/// Body of `POST /auth/register`.
class RegisterRequest {
  /// Creates a request.
  const RegisterRequest({
    required this.email,
    required this.password,
    required this.displayName,
  });

  /// Parses a request body.
  ///
  /// Missing or non-string fields become empty strings, so validators report
  /// them as "required" instead of crashing.
  factory RegisterRequest.fromJson(Map<String, Object?> json) =>
      RegisterRequest(
        email: _text(json['email']),
        password: _text(json['password']),
        displayName: _text(json['displayName']),
      );

  /// Email address.
  final String email;

  /// Plain password (sent once over the wire, stored only as a hash).
  final String password;

  /// Display name.
  final String displayName;

  /// Serializes the request to JSON.
  Map<String, Object?> toJson() => {
    'email': email,
    'password': password,
    'displayName': displayName,
  };
}

/// Body of `POST /auth/login`.
class LoginRequest {
  /// Creates a request.
  const LoginRequest({required this.email, required this.password});

  /// Parses a request body; see [RegisterRequest.fromJson] for leniency.
  factory LoginRequest.fromJson(Map<String, Object?> json) => LoginRequest(
    email: _text(json['email']),
    password: _text(json['password']),
  );

  /// Email address.
  final String email;

  /// Plain password.
  final String password;

  /// Serializes the request to JSON.
  Map<String, Object?> toJson() => {'email': email, 'password': password};
}

/// Response of a successful register or login.
class AuthResponse {
  /// Creates a response.
  const AuthResponse({required this.token, required this.user});

  /// Parses the JSON produced by [toJson].
  factory AuthResponse.fromJson(Map<String, Object?> json) => AuthResponse(
    token: json['token'] as String,
    user: User.fromJson((json['user'] as Map).cast<String, Object?>()),
  );

  /// JWT to send as `Authorization: Bearer <token>`.
  final String token;

  /// The authenticated user.
  final User user;

  /// Serializes the response to JSON.
  Map<String, Object?> toJson() => {'token': token, 'user': user.toJson()};
}

String _text(Object? value) => value is String ? value : '';
