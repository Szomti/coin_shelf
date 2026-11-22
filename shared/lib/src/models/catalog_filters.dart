import 'coin_type.dart';

/// Values available for filtering the catalogue, e.g. to fill dropdowns.
class CatalogFilters {
  /// Creates the filter description.
  const CatalogFilters({
    required this.types,
    required this.series,
    required this.compositions,
    required this.faceValues,
    this.minYear,
    this.maxYear,
  });

  /// Parses the JSON produced by [toJson].
  factory CatalogFilters.fromJson(Map<String, Object?> json) => CatalogFilters(
    types: [
      for (final t in json['types'] as List) CoinType.fromValue(t as String),
    ],
    series: (json['series'] as List).cast<String>(),
    compositions: (json['compositions'] as List).cast<String>(),
    faceValues: [
      for (final v in json['faceValues'] as List) (v as num).toDouble(),
    ],
    minYear: json['minYear'] as int?,
    maxYear: json['maxYear'] as int?,
  );

  /// Coin types present in the catalogue.
  final List<CoinType> types;

  /// Series names, sorted alphabetically.
  final List<String> series;

  /// Compositions, sorted alphabetically.
  final List<String> compositions;

  /// Distinct nominal values, ascending.
  final List<double> faceValues;

  /// Earliest minting year in the catalogue (`null` for an empty catalogue).
  final int? minYear;

  /// Latest minting year in the catalogue (`null` for an empty catalogue).
  final int? maxYear;

  /// Serializes the filters to JSON.
  Map<String, Object?> toJson() => {
    'types': [for (final t in types) t.value],
    'series': series,
    'compositions': compositions,
    'faceValues': faceValues,
    'minYear': minYear,
    'maxYear': maxYear,
  };
}
