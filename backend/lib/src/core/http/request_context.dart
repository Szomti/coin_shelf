import 'package:shelf/shelf.dart';

/// `request.context` key holding the authenticated user's id (`int`).
const userIdContextKey = 'userId';

/// The authenticated user's id, or `null` for anonymous requests.
int? optionalUserId(Request request) {
  final id = request.context[userIdContextKey];
  return id is int ? id : null;
}
