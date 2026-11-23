import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_providers.dart';

/// Reads series completion progress (`/me/series*`).
class SeriesRepository {
  /// Creates a repository that sends its requests through the given client.
  SeriesRepository(this._api);

  final ApiClient _api;

  /// Loads the progress of the user's series.
  ///
  /// [q] filters by name, [scope] chooses between the series the user collects
  /// and all series.
  Future<List<SeriesProgress>> list({
    String? q,
    required SeriesSort sort,
    required SeriesScope scope,
  }) async {
    final json = await _api.get(
      '/me/series',
      query: {'q': ?q, 'sort': sort.value, 'scope': scope.value},
    );
    return [
      for (final item in json as List)
        SeriesProgress.fromJson((item as Map).cast<String, Object?>()),
    ];
  }

  /// Loads one page of the coins of series [name] with the given [status].
  ///
  /// Every coin carries `ownedQuantity` (0 for missing coins). Throws
  /// [ApiException] with 404 for an unknown series.
  Future<Page<CatalogCoin>> coins({
    required String name,
    required SeriesCoinStatus status,
    int page = 1,
    int pageSize = CoinQuery.defaultPageSize,
  }) async {
    final json = await _api.get(
      '/me/series/coins',
      query: {
        'name': name,
        'status': status.value,
        'page': '$page',
        'pageSize': '$pageSize',
      },
    );
    return Page.fromJson(
      (json as Map).cast<String, Object?>(),
      CatalogCoin.fromJson,
    );
  }
}

/// Provides the [SeriesRepository].
final seriesRepositoryProvider = Provider<SeriesRepository>(
  (ref) => SeriesRepository(ref.watch(apiClientProvider)),
);
