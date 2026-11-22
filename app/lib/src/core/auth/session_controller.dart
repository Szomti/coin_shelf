import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Signed-in state: the JWT and the user it belongs to.
class Session {
  /// Creates a session.
  const Session({required this.token, required this.user});

  /// JWT sent as the `Authorization: Bearer` header.
  final String token;

  /// The signed-in user.
  final User user;
}

/// Provides the [SharedPreferences] instance.
///
/// Must be overridden in `ProviderScope` after `SharedPreferences.getInstance`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

/// Holds the current [Session], or `null` for a guest.
final sessionProvider = NotifierProvider<SessionController, Session?>(
  SessionController.new,
);

/// Keeps the session in memory and persists it in [SharedPreferences].
class SessionController extends Notifier<Session?> {
  static const _tokenKey = 'auth.token';
  static const _userKey = 'auth.user';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Session? build() => _restore();

  /// Stores the result of a successful register or login.
  Future<void> signIn(AuthResponse response) async {
    state = Session(token: response.token, user: response.user);
    await _prefs.setString(_tokenKey, response.token);
    await _prefs.setString(_userKey, jsonEncode(response.user.toJson()));
  }

  /// Clears the session, both in memory and in storage.
  Future<void> signOut() async {
    state = null;
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
  }

  Session? _restore() {
    final token = _prefs.getString(_tokenKey);
    final rawUser = _prefs.getString(_userKey);
    if (token == null || rawUser == null) return null;
    try {
      final json = (jsonDecode(rawUser) as Map).cast<String, Object?>();
      return Session(token: token, user: User.fromJson(json));
    } on Object {
      // Corrupted storage: treat as signed out.
      return null;
    }
  }
}
