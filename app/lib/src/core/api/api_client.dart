import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared/shared.dart';

/// Error returned by [ApiClient] for any failed call.
class ApiException implements Exception {
  /// Creates an exception for an HTTP response with [statusCode].
  const ApiException(this.statusCode, this.error);

  /// Creates an exception for a request that never got a response.
  const ApiException.network()
    : statusCode = 0,
      error = const ApiError("Can't reach the server");

  /// HTTP status code, or `0` when the server could not be reached.
  final int statusCode;

  /// Error body, with a user-facing message and per-field messages.
  final ApiError error;

  /// Whether the server could not be reached.
  bool get isNetworkError => statusCode == 0;

  /// Message safe to show in the UI.
  String get message => error.message;

  @override
  String toString() => 'ApiException($statusCode, ${error.message})';
}

/// Thin HTTP layer over the REST API.
///
/// Adds the `Authorization: Bearer` header, decodes JSON and maps failures to
/// [ApiException]. A 401 response additionally calls `onUnauthorized`, so the
/// session can be cleared.
class ApiClient {
  /// Creates a client sending requests to the base URL through an HTTP client.
  ///
  /// The `tokenProvider` returns the current JWT, or `null` for guests.
  ApiClient({
    required this._client,
    required String baseUrl,
    required this._tokenProvider,
    this._onUnauthorized,
    this._timeout = const Duration(seconds: 15),
  }) : _baseUri = Uri.parse(baseUrl);

  final http.Client _client;
  final Uri _baseUri;
  final String? Function() _tokenProvider;
  final void Function()? _onUnauthorized;
  final Duration _timeout;

  /// Sends a GET request and returns the decoded JSON body.
  Future<Object?> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  /// Sends a POST request with a JSON [body] and returns the decoded response.
  Future<Object?> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  /// Sends a PUT request with a JSON [body] and returns the decoded response.
  Future<Object?> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  /// Sends a DELETE request.
  Future<void> delete(String path) => _send('DELETE', path);

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final uri = _baseUri.replace(
      path: path,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    final token = _tokenProvider();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      );
    } on Exception {
      // Covers ClientException, SocketException and TimeoutException.
      throw const ApiException.network();
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      return response.body.isEmpty ? null : jsonDecode(response.body);
    }
    if (status == 401) _onUnauthorized?.call();
    throw ApiException(status, _errorFrom(response));
  }

  ApiError _errorFrom(http.Response response) {
    if (response.statusCode >= 500) {
      return const ApiError('Something went wrong');
    }
    try {
      final json = jsonDecode(response.body);
      if (json is Map) return ApiError.fromJson(json.cast<String, Object?>());
    } on FormatException {
      // Not a JSON body; fall through to the generic message.
    }
    return ApiError('Request failed (${response.statusCode})');
  }
}
