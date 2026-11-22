import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../../core/http/json.dart';
import '../auth/auth_middleware.dart';
import 'series_service.dart';

/// HTTP routes of series progress, mounted under `/me/series` (the caller
/// wraps them in `requireAuth`).
class SeriesController {
  /// Creates the controller on top of the given service.
  SeriesController(this._service);

  final SeriesService _service;

  static const _noStore = {'cache-control': 'no-store'};

  /// Routes: `GET /` (progress per series), `GET /coins` (coins of a series).
  Router get router => Router()
    ..get('/', _list)
    ..get('/coins', _coins);

  Future<Response> _list(Request request) async {
    final series = await _service.list(
      userIdOf(request),
      request.url.queryParameters,
    );
    return jsonResponse([
      for (final s in series) s.toJson(),
    ], headers: _noStore);
  }

  Future<Response> _coins(Request request) async {
    final page = await _service.coins(
      userIdOf(request),
      request.url.queryParameters,
    );
    return jsonResponse(page.toJson((c) => c.toJson()), headers: _noStore);
  }
}
