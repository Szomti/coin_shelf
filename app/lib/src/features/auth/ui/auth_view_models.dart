import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_form_state.dart';

/// Holds the state of the sign-in form and performs the sign-in.
final loginViewModelProvider =
    NotifierProvider.autoDispose<LoginViewModel, AuthFormState>(
      LoginViewModel.new,
    );

/// Holds the state of the registration form and performs the registration.
final registerViewModelProvider =
    NotifierProvider.autoDispose<RegisterViewModel, AuthFormState>(
      RegisterViewModel.new,
    );

/// Sign-in form logic.
class LoginViewModel extends Notifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  /// Signs in; returns the user on success and `null` when the form must be
  /// corrected (the reason is then in [state]).
  ///
  /// On success the session is stored, and the router leaves the login page.
  Future<User?> submit({
    required String email,
    required String password,
  }) async {
    if (state.isSubmitting) return null;
    final repository = ref.read(authRepositoryProvider);
    final session = ref.read(sessionProvider.notifier);
    state = const AuthFormState(isSubmitting: true);
    try {
      final response = await repository.login(
        LoginRequest(email: email.trim(), password: password),
      );
      await session.signIn(response);
      return response.user;
    } on ApiException catch (e) {
      if (ref.mounted) state = authErrorState(e);
      return null;
    }
  }

  /// Forgets the server's message for [field] once the user edits it.
  void clearFieldError(String field) => state = state.withoutFieldError(field);
}

/// Registration form logic.
class RegisterViewModel extends Notifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  /// Registers and signs in; returns the user on success and `null` when the
  /// form must be corrected (the reason is then in [state]).
  Future<User?> submit({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (state.isSubmitting) return null;
    final repository = ref.read(authRepositoryProvider);
    final session = ref.read(sessionProvider.notifier);
    state = const AuthFormState(isSubmitting: true);
    try {
      final response = await repository.register(
        RegisterRequest(
          email: email.trim(),
          password: password,
          displayName: displayName.trim(),
        ),
      );
      await session.signIn(response);
      return response.user;
    } on ApiException catch (e) {
      if (ref.mounted) state = authErrorState(e);
      return null;
    }
  }

  /// Forgets the server's message for [field] once the user edits it.
  void clearFieldError(String field) => state = state.withoutFieldError(field);
}

/// Asks the server who the stored token belongs to.
///
/// A 401 signs the app out (see `ApiClient`), so an expired token is noticed as
/// soon as the account page is opened.
final sessionCheckProvider = FutureProvider.autoDispose<User>(
  (ref) => ref.watch(authRepositoryProvider).me(),
);
