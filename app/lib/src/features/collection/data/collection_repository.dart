import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_providers.dart';

/// Reads and changes the signed-in user's collection (`/me/collection*`).
class CollectionRepository {
  /// Creates a repository that sends its requests through the given client.
  CollectionRepository(this._api);

  final ApiClient _api;

  /// Loads one page of the user's coins (with totals) matching [query].
  Future<Page<CollectionEntry>> entries(CoinQuery query) async {
    final json = await _api.get(
      '/me/collection',
      query: query.toQueryParameters(),
    );
    return Page.fromJson(
      (json as Map).cast<String, Object?>(),
      CollectionEntry.fromJson,
    );
  }

  /// Loads the totals shown above the collection.
  Future<CollectionStats> stats() async {
    final json = await _api.get('/me/collection/stats');
    return CollectionStats.fromJson((json as Map).cast<String, Object?>());
  }

  /// Adds an entry; throws [ApiException] with 400 or 404 (unknown coin).
  Future<CollectionItem> add(CollectionItemRequest request) async {
    final json = await _api.post(
      '/me/collection/items',
      body: request.toJson(),
    );
    return CollectionItem.fromJson((json as Map).cast<String, Object?>());
  }

  /// Replaces entry [id]; throws [ApiException] with 400, 403 or 404.
  Future<CollectionItem> update(int id, CollectionItemRequest request) async {
    final json = await _api.put(
      '/me/collection/items/$id',
      body: request.toJson(),
    );
    return CollectionItem.fromJson((json as Map).cast<String, Object?>());
  }

  /// Deletes entry [id]; throws [ApiException] with 403 or 404.
  Future<void> delete(int id) => _api.delete('/me/collection/items/$id');
}

/// Provides the [CollectionRepository].
final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => CollectionRepository(ref.watch(apiClientProvider)),
);
