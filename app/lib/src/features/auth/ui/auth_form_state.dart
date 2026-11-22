import '../../../core/api/api_client.dart';

/// State of a sign-in or registration form.
class AuthFormState {
  /// Creates a state; the default is an idle form without errors.
  const AuthFormState({
    this.isSubmitting = false,
    this.fieldErrors = const {},
    this.formError,
  });

  /// Whether a request is in flight (the submit button is disabled).
  final bool isSubmitting;

  /// Messages from the server, by request field name (`email`, `password`…).
  final Map<String, String> fieldErrors;

  /// Message that belongs to the whole form, shown under it.
  final String? formError;

  /// Returns a copy without the server error of [field].
  AuthFormState withoutFieldError(String field) {
    if (!fieldErrors.containsKey(field)) return this;
    return AuthFormState(
      isSubmitting: isSubmitting,
      fieldErrors: {...fieldErrors}..remove(field),
      formError: formError,
    );
  }
}

/// Turns a failed auth request into form state.
///
/// 400 keeps the per-field messages, a 409 (email already registered) is shown
/// at the email field, and everything else becomes a form-level message.
AuthFormState authErrorState(ApiException error) {
  switch (error.statusCode) {
    case 400:
      final fields = error.error.fieldErrors;
      return AuthFormState(
        fieldErrors: fields,
        formError: fields.isEmpty ? error.message : null,
      );
    case 409:
      return AuthFormState(fieldErrors: {'email': error.message});
    case 429:
      return const AuthFormState(
        formError: 'Too many attempts, try again later',
      );
    default:
      return AuthFormState(formError: error.message);
  }
}
