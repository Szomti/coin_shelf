import 'package:shared/shared.dart';

import '../../core/http/api_exception.dart';
import 'series_repository.dart';

/// Business rules of series progress.
class SeriesService {
  /// Creates the service on top of the given repository.
  SeriesService(this._repository);

  final SeriesRepository _repository;

  /// Longest accepted series name.
  static const maxNameLength = 200;

  /// Progress of the series for [userId]; [params] are the query parameters of
  /// `GET /me/series` (400 on invalid values).
  Future<List<SeriesProgress>> list(int userId, Map<String, String> params) {
    final errors = <String, String>{};
    final q = params['q']?.trim();
    if (q != null && q.length > CoinQuery.maxSearchLength) {
      errors['q'] = 'Must be at most ${CoinQuery.maxSearchLength} characters.';
    }
    final sort = params.containsKey('sort')
        ? SeriesSort.tryParse(params['sort'])
        : SeriesSort.progress;
    if (sort == null) errors['sort'] = 'Must be one of: progress, name.';
    final scope = params.containsKey('scope')
        ? SeriesScope.tryParse(params['scope'])
        : SeriesScope.owned;
    if (scope == null) errors['scope'] = 'Must be one of: owned, all.';
    if (errors.isNotEmpty) {
      throw ValidationException(errors, 'Invalid query parameters');
    }
    return _repository.progress(
      userId,
      q: q == null || q.isEmpty ? null : q,
      sort: sort!,
      scope: scope!,
    );
  }

  /// Coins of one series (400 without `name`, 404 for an unknown series).
  Future<Page<CatalogCoin>> coins(
    int userId,
    Map<String, String> params,
  ) async {
    final errors = <String, String>{};
    final name = params['name']?.trim();
    if (name == null || name.isEmpty) {
      errors['name'] = 'Series name is required.';
    } else if (name.length > maxNameLength) {
      errors['name'] = 'Must be at most $maxNameLength characters.';
    }
    final status = params.containsKey('status')
        ? SeriesCoinStatus.tryParse(params['status'])
        : SeriesCoinStatus.missing;
    if (status == null) {
      errors['status'] = 'Must be one of: missing, owned, all.';
    }
    final page = _integer(params, 'page', 1, 1, 1 << 30, errors);
    final pageSize = _integer(
      params,
      'pageSize',
      CoinQuery.defaultPageSize,
      1,
      CoinQuery.maxPageSize,
      errors,
    );
    if (errors.isNotEmpty) {
      throw ValidationException(errors, 'Invalid query parameters');
    }
    if (!await _repository.exists(name!)) {
      throw const NotFoundException('Series not found');
    }
    return _repository.coins(
      userId,
      name: name,
      status: status!,
      page: page,
      pageSize: pageSize,
    );
  }

  static int _integer(
    Map<String, String> params,
    String key,
    int fallback,
    int min,
    int max,
    Map<String, String> errors,
  ) {
    final raw = params[key];
    if (raw == null) return fallback;
    final value = int.tryParse(raw);
    if (value == null || value < min || value > max) {
      errors[key] = 'Must be a whole number from $min to $max.';
      return fallback;
    }
    return value;
  }
}
