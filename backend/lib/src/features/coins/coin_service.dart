import 'package:shared/shared.dart';

import '../../core/http/api_exception.dart';
import 'coin_repository.dart';

/// Business rules of the public coin catalogue.
class CoinService {
  /// Creates the service on top of [_repository].
  CoinService(this._repository);

  final CoinRepository _repository;

  /// Validates raw query [params] and returns the matching page of coins.
  ///
  /// Throws a [ValidationException] listing every invalid parameter.
  Future<Page<CatalogCoin>> list(Map<String, String> params) {
    try {
      return _repository.search(CoinQuery.fromQueryParameters(params));
    } on CoinQueryException catch (e) {
      throw ValidationException(e.fieldErrors, 'Invalid query parameters');
    }
  }

  /// Returns the values available for filtering.
  Future<CatalogFilters> filters() => _repository.filters();

  /// Returns the coin with [id] or throws [NotFoundException].
  Future<CoinDetail> detail(int id) async {
    final coin = await _repository.findById(id);
    if (coin == null) throw const NotFoundException('Coin not found');
    return CoinDetail(coin);
  }
}
