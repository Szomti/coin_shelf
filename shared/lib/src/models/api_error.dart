/// Error body returned by every failing API call.
///
/// [fieldErrors] maps request field names to a message, so forms can show the
/// message next to the offending input.
class ApiError {
  /// Creates an error with a general [message] and optional [fieldErrors].
  const ApiError(this.message, {this.fieldErrors = const {}});

  /// Parses the JSON produced by [toJson].
  factory ApiError.fromJson(Map<String, Object?> json) {
    final raw = json['fieldErrors'];
    return ApiError(
      json['message'] as String? ?? 'Unknown error',
      fieldErrors: raw is Map
          ? {for (final e in raw.entries) e.key as String: e.value as String}
          : const {},
    );
  }

  /// Human readable description of what went wrong.
  final String message;

  /// Per-field validation messages (empty when not a validation error).
  final Map<String, String> fieldErrors;

  /// Serializes the error; `fieldErrors` is omitted when empty.
  Map<String, Object?> toJson() => {
    'message': message,
    if (fieldErrors.isNotEmpty) 'fieldErrors': fieldErrors,
  };
}
