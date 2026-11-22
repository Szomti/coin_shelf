import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

// SQL fragments shared by the catalogue and the collection queries, so both
// filter and sort the same way.

/// Columns of a [CatalogCoin] (unqualified, `FROM coins`).
const catalogColumns = '''
  id, title, face_value::float8 AS face_value, currency, coin_type, series,
  min_year, max_year, composition, weight_g, diameter_mm,
  obverse_thumbnail_url, reverse_thumbnail_url
''';

/// Column or alias to sort by.
///
/// These are the only dynamic SQL identifiers and come from a fixed whitelist,
/// never from request text. The collection-only aliases exist in the collection
/// query.
const sortColumns = {
  CoinSortField.title: 'title',
  CoinSortField.year: 'min_year',
  CoinSortField.faceValue: 'face_value',
  CoinSortField.weight: 'weight_g',
  CoinSortField.diameter: 'diameter_mm',
  CoinSortField.acquiredOn: 'earliest_acquired_on',
  CoinSortField.pricePaid: 'total_spent_minor',
  CoinSortField.quantity: 'total_quantity',
};

/// Builds the WHERE clause of [query] (fixed fragments, values as parameters).
(String, Map<String, Object?>) buildCoinWhere(CoinQuery query) {
  final conditions = <String>[];
  final params = <String, Object?>{};
  if (query.q != null) {
    conditions.add('(title ILIKE @q OR series ILIKE @q)');
    params['q'] = '%${escapeLike(query.q!)}%';
  }
  if (query.type != null) {
    conditions.add('coin_type = @type');
    params['type'] = query.type!.value;
  }
  if (query.series != null) {
    conditions.add('series = @series');
    params['series'] = query.series;
  }
  if (query.composition != null) {
    conditions.add('composition = @composition');
    params['composition'] = query.composition;
  }
  if (query.faceValue != null) {
    conditions.add('face_value = @face_value');
    params['face_value'] = TypedValue(Type.numeric, query.faceValue.toString());
  }
  // A coin matches a year range when its minting years overlap it.
  if (query.minYear != null) {
    conditions.add('COALESCE(max_year, min_year) >= @min_year');
    params['min_year'] = query.minYear;
  }
  if (query.maxYear != null) {
    conditions.add('min_year <= @max_year');
    params['max_year'] = query.maxYear;
  }
  final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
  return (where, params);
}

/// Escapes the LIKE wildcards (percent, underscore) and the backslash
/// escape character, so user text is matched literally by ILIKE.
String escapeLike(String text) =>
    text.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');

/// Maps a row selected with [catalogColumns] (plus optional `owned_quantity`).
CatalogCoin catalogCoinFromMap(Map<String, Object?> m) => CatalogCoin(
  id: m['id'] as int,
  title: m['title'] as String,
  faceValue: m['face_value'] as double,
  currency: m['currency'] as String,
  coinType: CoinType.fromValue(m['coin_type'] as String),
  series: m['series'] as String?,
  minYear: m['min_year'] as int,
  maxYear: m['max_year'] as int?,
  composition: m['composition'] as String?,
  weightGrams: m['weight_g'] as double?,
  diameterMm: m['diameter_mm'] as double?,
  obverseThumbnailUrl: m['obverse_thumbnail_url'] as String?,
  reverseThumbnailUrl: m['reverse_thumbnail_url'] as String?,
  ownedQuantity: m['owned_quantity'] as int?,
);
