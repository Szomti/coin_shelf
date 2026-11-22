import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../../core/http/api_exception.dart';
import '../../core/http/json.dart';
import '../auth/auth_middleware.dart';
import 'collection_service.dart';

/// HTTP routes of the user's collection, mounted under `/me/collection`
/// (the caller wraps them in `requireAuth`).
class CollectionController {
  /// Creates the controller on top of the given service.
  CollectionController(this._service);

  final CollectionService _service;

  static const _noStore = {'cache-control': 'no-store'};

  /// Routes: `GET /`, `GET /stats`, `GET|POST /items`, `PUT|DELETE /items/<id>`.
  Router get router => Router()
    ..get('/', _list)
    ..get('/stats', _stats)
    ..get('/items', _items)
    ..post('/items', _add)
    ..put('/items/<id>', _update)
    ..delete('/items/<id>', _delete);

  Future<Response> _list(Request request) async {
    final page = await _service.list(
      userIdOf(request),
      request.url.queryParameters,
    );
    return jsonResponse(page.toJson((e) => e.toJson()), headers: _noStore);
  }

  Future<Response> _stats(Request request) async => jsonResponse(
    (await _service.stats(userIdOf(request))).toJson(),
    headers: _noStore,
  );

  Future<Response> _items(Request request) async {
    final raw = request.url.queryParameters['coinId'];
    final coinId = raw == null ? null : int.tryParse(raw);
    if (raw != null && coinId == null) {
      throw const ValidationException({'coinId': 'Must be a whole number.'});
    }
    final items = await _service.items(userIdOf(request), coinId: coinId);
    return jsonResponse([for (final i in items) i.toJson()], headers: _noStore);
  }

  Future<Response> _add(Request request) async {
    final body = CollectionItemRequest.fromJson(await readJson(request));
    final item = await _service.add(userIdOf(request), body);
    return jsonResponse(
      item.toJson(),
      status: 201,
      headers: {..._noStore, 'location': '/me/collection/items/${item.id}'},
    );
  }

  Future<Response> _update(Request request, String id) async {
    final itemId = _parseId(id);
    final body = CollectionItemRequest.fromJson(await readJson(request));
    final item = await _service.update(userIdOf(request), itemId, body);
    return jsonResponse(item.toJson(), headers: _noStore);
  }

  Future<Response> _delete(Request request, String id) async {
    await _service.remove(userIdOf(request), _parseId(id));
    return Response(204, headers: _noStore);
  }

  static int _parseId(String id) =>
      int.tryParse(id) ??
      (throw const ValidationException({'id': 'Must be a whole number.'}));
}
