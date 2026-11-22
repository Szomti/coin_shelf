import 'package:shared/shared.dart';

import '../../core/cache/ttl_cache.dart';
import '../../core/http/api_exception.dart';
import '../collection/collection_repository.dart';
import 'coin_repository.dart';

/// Business rules of the public coin catalogue.
///
/// The catalogue is read-only at runtime (only the import script changes it),
/// so results are cached for a few minutes instead of being invalidated.
class CoinService {
  /// Creates the service on top of the given repository.
  ///
  /// Cache sizes and lifetimes can be overridden (tests pass a fake clock
  /// through the caches).
  CoinService(
    this._repository, {
    CollectionRepository? collection,
    TtlCache<String, Page<CatalogCoin>>? listCache,
    TtlCache<int, CoinDetail>? detailCache,
    TtlCache<String, CatalogFilters>? filtersCache,
    // A private name cannot be a named parameter, so assign it here.
    // ignore: prefer_initializing_formals
  }) : _collection = collection,
       _listCache =
           listCache ??
           TtlCache(ttl: const Duration(minutes: 5), maxEntries: 500),
       _detailCache =
           detailCache ??
           TtlCache(ttl: const Duration(minutes: 5), maxEntries: 500),
       _filtersCache =
           filtersCache ?? TtlCache(ttl: const Duration(minutes: 10));

  final CoinRepository _repository;
  final CollectionRepository? _collection;
  final TtlCache<String, Page<CatalogCoin>> _listCache;
  final TtlCache<int, CoinDetail> _detailCache;
  final TtlCache<String, CatalogFilters> _filtersCache;

  /// Validates raw query [params] and returns the matching page of coins.
  ///
  /// Equal queries share one cache entry (the key is the normalized query).
  /// With [userId] the result contains `ownedQuantity`, is personal and
  /// therefore bypasses the cache. Throws a [ValidationException] listing
  /// every invalid parameter.
  Future<Page<CatalogCoin>> list(Map<String, String> params, {int? userId}) {
    final CoinQuery query;
    try {
      query = CoinQuery.fromQueryParameters(params);
    } on CoinQueryException catch (e) {
      throw ValidationException(e.fieldErrors, 'Invalid query parameters');
    }
    if (userId != null) return _repository.search(query, userId: userId);
    final normalized = query.toQueryParameters();
    final key = (normalized.keys.toList()..sort())
        .map((k) => '$k=${Uri.encodeQueryComponent(normalized[k]!)}')
        .join('&');
    return _listCache.getOrLoad(key, () => _repository.search(query));
  }

  /// Returns the values available for filtering.
  Future<CatalogFilters> filters() =>
      _filtersCache.getOrLoad('all', _repository.filters);

  /// Returns the coin with [id] or throws [NotFoundException].
  ///
  /// The coin itself is cached; with [userId] the user's own entries of it
  /// ([CoinDetail.myItems]) are loaded fresh and added. Missing coins are not
  /// cached, so a freshly imported coin shows up at once.
  Future<CoinDetail> detail(int id, {int? userId}) async {
    final base = await _detailCache.getOrLoad(id, () async {
      final coin = await _repository.findById(id);
      if (coin == null) throw const NotFoundException('Coin not found');
      return CoinDetail(coin);
    });
    final collection = _collection;
    if (userId == null || collection == null) return base;
    return CoinDetail(
      base.coin,
      myItems: await collection.listItems(userId, coinId: id),
    );
  }
}
