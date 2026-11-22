import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'api_exception.dart';

/// Builds a JSON response with `Content-Type: application/json; charset=utf-8`.
Response jsonResponse(
  Object? body, {
  int status = 200,
  Map<String, Object> headers = const {},
}) => Response(
  status,
  body: jsonEncode(body),
  headers: {...headers, 'content-type': 'application/json; charset=utf-8'},
);

/// Reads the request body as a JSON object.
///
/// Throws a 400 [ValidationException] when the body is empty, is not valid
/// JSON or is not a JSON object.
Future<Map<String, Object?>> readJson(Request request) async {
  final Object? decoded;
  try {
    decoded = jsonDecode(await request.readAsString());
  } on FormatException {
    throw const ValidationException({}, 'Request body is not valid JSON');
  }
  if (decoded is! Map<String, Object?>) {
    throw const ValidationException({}, 'Request body must be a JSON object');
  }
  return decoded;
}
