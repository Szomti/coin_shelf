import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../../core/http/api_exception.dart';
import '../../core/http/json.dart';
import '../../core/http/request_context.dart';
import 'coin_service.dart';

/// HTTP routes of the public catalogue, mounted under `/coins`.
class CoinController {
  /// Creates the controller on top of the given service.
  CoinController(this._service);

  final CoinService _service;

  /// Routes: `GET /`, `GET /filters`, `GET /<id>`.
  Router get router => Router()
    ..get('/', _list)
    ..get('/filters', _filters)
    ..get('/<id>', _detail);

  Future<Response> _list(Request request) async {
    final page = await _service.list(
      request.url.queryParameters,
      userId: optionalUserId(request),
    );
    return jsonResponse(page.toJson((c) => c.toJson()));
  }

  Future<Response> _filters(Request request) async =>
      jsonResponse((await _service.filters()).toJson());

  Future<Response> _detail(Request request, String id) async {
    final coinId = int.tryParse(id);
    if (coinId == null) {
      throw const ValidationException({'id': 'Must be a whole number.'});
    }
    return jsonResponse(
      (await _service.detail(coinId, userId: optionalUserId(request))).toJson(),
    );
  }
}
