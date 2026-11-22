import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';

import 'api_exception.dart';
import 'json.dart';

/// Turns exceptions into JSON error responses.
///
/// [ApiException] keeps its status code and message. Anything else is logged
/// and answered with a generic 500, so internals never reach the client.
Middleware errorHandler({void Function(String message)? log}) {
  final write = log ?? print;
  return (inner) => (request) async {
    try {
      return await inner(request);
    } on ApiException catch (e) {
      return jsonResponse(
        ApiError(e.message, fieldErrors: e.fieldErrors).toJson(),
        status: e.statusCode,
      );
    } on HijackException {
      rethrow;
    } catch (e, stack) {
      write('Unhandled error on ${request.method} ${request.url}: $e\n$stack');
      return jsonResponse(
        const ApiError('Internal server error').toJson(),
        status: 500,
      );
    }
  };
}

/// Allows cross-origin calls from [origin] only (no header when it is `null`).
///
/// Answers `OPTIONS` pre-flight requests itself with 204.
Middleware cors(String? origin) =>
    (inner) => (request) async {
      if (origin == null) return inner(request);
      final headers = {
        'access-control-allow-origin': origin,
        'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
        'access-control-allow-headers': 'content-type, authorization',
        'access-control-max-age': '600',
        'vary': 'Origin',
      };
      if (request.method == 'OPTIONS') {
        return Response(204, headers: headers);
      }
      return (await inner(request)).change(headers: headers);
    };

/// Adds basic hardening headers to every response.
Middleware securityHeaders() =>
    (inner) => (request) async {
      final response = await inner(request);
      return response.change(
        headers: {
          'x-content-type-options': 'nosniff',
          'referrer-policy': 'no-referrer',
          'x-frame-options': 'DENY',
        },
      );
    };

/// Rejects request bodies larger than [maxBytes] with 413.
///
/// Checks `Content-Length` up front and counts bytes for bodies without it.
Middleware bodySizeLimit(int maxBytes) =>
    (inner) => (request) async {
      final length = request.contentLength;
      if (length != null) {
        if (length > maxBytes) throw const PayloadTooLargeException();
        return inner(request);
      }
      var received = 0;
      final limited = request.read().map((chunk) {
        received += chunk.length;
        if (received > maxBytes) throw const PayloadTooLargeException();
        return chunk;
      });
      return inner(request.change(body: limited));
    };
