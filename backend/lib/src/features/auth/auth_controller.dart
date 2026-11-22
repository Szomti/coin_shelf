import 'dart:io';

import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../../core/http/json.dart';
import 'auth_middleware.dart';
import 'auth_service.dart';

/// HTTP routes of authentication, mounted under `/auth`.
class AuthController {
  /// Creates the controller on top of the given service.
  AuthController(this._service);

  final AuthService _service;

  /// Routes: `POST /register`, `POST /login`, `GET /me` (needs a token).
  Router get router => Router()
    ..post('/register', _register)
    ..post('/login', _login)
    ..get('/me', const Pipeline().addMiddleware(requireAuth()).addHandler(_me));

  Future<Response> _register(Request request) async {
    final body = RegisterRequest.fromJson(await readJson(request));
    return jsonResponse(
      (await _service.register(body)).toJson(),
      status: 201,
      headers: _noStore,
    );
  }

  Future<Response> _login(Request request) async {
    final body = LoginRequest.fromJson(await readJson(request));
    final auth = await _service.login(body, _clientId(request));
    return jsonResponse(auth.toJson(), headers: _noStore);
  }

  Future<Response> _me(Request request) async => jsonResponse(
    (await _service.me(userIdOf(request))).toJson(),
    headers: _noStore,
  );

  static const _noStore = {'cache-control': 'no-store'};

  /// Remote address of the caller (part of the login rate-limit key).
  static String _clientId(Request request) {
    final info = request.context['shelf.io.connection_info'];
    return info is HttpConnectionInfo ? info.remoteAddress.address : 'unknown';
  }
}
