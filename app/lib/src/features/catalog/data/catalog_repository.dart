import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_providers.dart';

/// Reads the public coin catalogue (`/coins*`).
///
/// With a signed-in session the API adds the user's `ownedQuantity` and
/// `myItems`, because [ApiClient] sends the token.
class CatalogRepository {
  /// Creates a repository that sends its requests through the given client.
  CatalogRepository(this._api);

  final ApiClient _api;

  /// Loads one page of coins matching [query].
  Future<Page<CatalogCoin>> coins(CoinQuery query) async {
    final json = await _api.get('/coins', query: query.toQueryParameters());
    return Page.fromJson(
      (json as Map).cast<String, Object?>(),
      CatalogCoin.fromJson,
    );
  }

  /// Loads the values available in the filter controls.
  Future<CatalogFilters> filters() async {
    final json = await _api.get('/coins/filters');
    return CatalogFilters.fromJson((json as Map).cast<String, Object?>());
  }

  /// Loads the coin with [id]; throws [ApiException] with 404 if unknown.
  Future<CoinDetail> coin(int id) async {
    final json = await _api.get('/coins/$id');
    return CoinDetail.fromJson((json as Map).cast<String, Object?>());
  }
}

/// Provides the [CatalogRepository].
final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider)),
);
