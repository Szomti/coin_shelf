/// An error that maps directly to an HTTP response.
///
/// Services throw these; the `errorHandler` middleware turns them into a JSON
/// `ApiError` body with [statusCode].
class ApiException implements Exception {
  /// Creates an exception with [statusCode], [message] and optional
  /// per-field messages.
  const ApiException(
    this.statusCode,
    this.message, {
    this.fieldErrors = const {},
  });

  /// HTTP status code of the response.
  final int statusCode;

  /// Human readable message.
  final String message;

  /// Per-field validation messages.
  final Map<String, String> fieldErrors;

  @override
  String toString() => 'ApiException($statusCode, $message)';
}

/// 400 – the request is malformed or fails validation.
class ValidationException extends ApiException {
  /// Creates a 400 error; [fieldErrors] says which inputs are wrong.
  const ValidationException(
    Map<String, String> fieldErrors, [
    String message = 'Validation failed',
  ]) : super(400, message, fieldErrors: fieldErrors);
}

/// 401 – missing or invalid credentials.
class UnauthorizedException extends ApiException {
  /// Creates a 401 error.
  const UnauthorizedException([String message = 'Authentication required'])
    : super(401, message);
}

/// 403 – authenticated, but not allowed to touch the resource.
class ForbiddenException extends ApiException {
  /// Creates a 403 error.
  const ForbiddenException([String message = 'Access denied'])
    : super(403, message);
}

/// 404 – the resource does not exist.
class NotFoundException extends ApiException {
  /// Creates a 404 error.
  const NotFoundException([String message = 'Not found']) : super(404, message);
}

/// 409 – the request conflicts with the current state (e.g. duplicate email).
class ConflictException extends ApiException {
  /// Creates a 409 error.
  const ConflictException(String message) : super(409, message);
}

/// 413 – the request body is larger than allowed.
class PayloadTooLargeException extends ApiException {
  /// Creates a 413 error.
  const PayloadTooLargeException() : super(413, 'Request body too large');
}

/// 429 – too many requests.
class TooManyRequestsException extends ApiException {
  /// Creates a 429 error.
  const TooManyRequestsException([
    String message = 'Too many requests, try again later',
  ]) : super(429, message);
}
