import 'package:shared/shared.dart';

/// Parses URL query parameters into a [CoinQuery].
///
/// Invalid parameters (e.g. from a hand-edited link) fall back to the default
/// query instead of failing, so the page always renders.
CoinQuery parseCoinQuery(
  Map<String, String> params, {
  bool collection = false,
}) {
  try {
    return CoinQuery.fromQueryParameters(params, collection: collection);
  } on CoinQueryException {
    return const CoinQuery();
  }
}

/// Builds `path?query` for [query], omitting values equal to the defaults so
/// URLs stay short (`/?q=silver&page=3`).
String coinQueryLocation(String path, CoinQuery query) {
  const defaults = CoinQuery();
  final params = query.toQueryParameters()
    ..removeWhere((key, value) => defaults.toQueryParameters()[key] == value);
  if (params.isEmpty) return path;
  return Uri(path: path, queryParameters: params).toString();
}

const Object _keep = Object();

/// Editing helpers for [CoinQuery], which only offers a page-level `copyWith`.
extension CoinQueryEditing on CoinQuery {
  /// Returns a copy with the given fields replaced.
  ///
  /// Pass `null` to clear a filter; omit a field to keep it. Changing anything
  /// except [page] resets the page to 1, because the result set changes.
  CoinQuery change({
    Object? q = _keep,
    Object? type = _keep,
    Object? series = _keep,
    Object? composition = _keep,
    Object? faceValue = _keep,
    Object? minYear = _keep,
    Object? maxYear = _keep,
    CoinSortField? sort,
    SortOrder? order,
    int? page,
  }) {
    T? pick<T>(Object? value, T? current) =>
        identical(value, _keep) ? current : value as T?;
    final changesResults =
        q != _keep ||
        type != _keep ||
        series != _keep ||
        composition != _keep ||
        faceValue != _keep ||
        minYear != _keep ||
        maxYear != _keep ||
        sort != null ||
        order != null;
    return CoinQuery(
      q: pick<String>(q, this.q),
      type: pick<CoinType>(type, this.type),
      series: pick<String>(series, this.series),
      composition: pick<String>(composition, this.composition),
      faceValue: pick<double>(faceValue, this.faceValue),
      minYear: pick<int>(minYear, this.minYear),
      maxYear: pick<int>(maxYear, this.maxYear),
      sort: sort ?? this.sort,
      order: order ?? this.order,
      page: page ?? (changesResults ? 1 : this.page),
      pageSize: pageSize,
    );
  }

  /// Returns a copy without search text and filters; sorting is kept.
  CoinQuery cleared() =>
      CoinQuery(sort: sort, order: order, pageSize: pageSize);

  /// Whether any filter (not the search text) is set.
  bool get hasFilters => activeFilterCount > 0;

  /// Number of active filters; the year range counts once.
  int get activeFilterCount =>
      (type != null ? 1 : 0) +
      (series != null ? 1 : 0) +
      (composition != null ? 1 : 0) +
      (faceValue != null ? 1 : 0) +
      (minYear != null || maxYear != null ? 1 : 0);
}
