import 'package:shelf/shelf.dart';

import '../../core/http/api_exception.dart';
import 'token_service.dart';

/// `request.context` key holding the authenticated user's id (`int`).
const userIdContextKey = 'userId';

/// Reads `Authorization: Bearer <jwt>` and, when the token is valid, stores
/// the user id in the request context. Requests without a (valid) token pass
/// through anonymously; use [requireAuth] to reject them.
///
/// Responses to authenticated requests get `Cache-Control: no-store`.
Middleware authMiddleware(TokenService tokens) =>
    (inner) => (request) async {
      final header = request.headers['authorization'];
      final token = (header != null && header.startsWith('Bearer '))
          ? header.substring(7).trim()
          : null;
      final userId = token == null ? null : tokens.verify(token);
      if (userId == null) return inner(request);

      final response = await inner(
        request.change(context: {userIdContextKey: userId}),
      );
      return response.change(headers: {'cache-control': 'no-store'});
    };

/// Rejects requests without a valid token with 401.
Middleware requireAuth() =>
    (inner) => (request) {
      if (request.context[userIdContextKey] is! int) {
        throw const UnauthorizedException();
      }
      return inner(request);
    };

/// The authenticated user's id; call only behind [requireAuth].
int userIdOf(Request request) => request.context[userIdContextKey]! as int;
