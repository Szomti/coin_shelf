import 'coin.dart';
import 'coin_type.dart';

/// Compact coin representation used in catalogue lists.
class CatalogCoin {
  /// Creates a list entry.
  const CatalogCoin({
    required this.id,
    required this.title,
    required this.faceValue,
    required this.currency,
    required this.coinType,
    this.series,
    required this.minYear,
    this.maxYear,
    this.composition,
    this.weightGrams,
    this.diameterMm,
    this.obverseThumbnailUrl,
    this.reverseThumbnailUrl,
    this.ownedQuantity,
  });

  /// Builds the list entry from a full [coin] (which must have an id).
  factory CatalogCoin.fromCoin(Coin coin, {int? ownedQuantity}) => CatalogCoin(
    id: coin.id!,
    title: coin.title,
    faceValue: coin.faceValue,
    currency: coin.currency,
    coinType: coin.coinType,
    series: coin.series,
    minYear: coin.minYear,
    maxYear: coin.maxYear,
    composition: coin.composition,
    weightGrams: coin.weightGrams,
    diameterMm: coin.diameterMm,
    obverseThumbnailUrl: coin.obverseThumbnailUrl,
    reverseThumbnailUrl: coin.reverseThumbnailUrl,
    ownedQuantity: ownedQuantity,
  );

  /// Parses the JSON produced by [toJson].
  factory CatalogCoin.fromJson(Map<String, Object?> json) => CatalogCoin(
    id: json['id'] as int,
    title: json['title'] as String,
    faceValue: (json['faceValue'] as num).toDouble(),
    currency: json['currency'] as String,
    coinType: CoinType.fromValue(json['coinType'] as String?),
    series: json['series'] as String?,
    minYear: json['minYear'] as int,
    maxYear: json['maxYear'] as int?,
    composition: json['composition'] as String?,
    weightGrams: (json['weightGrams'] as num?)?.toDouble(),
    diameterMm: (json['diameterMm'] as num?)?.toDouble(),
    obverseThumbnailUrl: json['obverseThumbnailUrl'] as String?,
    reverseThumbnailUrl: json['reverseThumbnailUrl'] as String?,
    ownedQuantity: json['ownedQuantity'] as int?,
  );

  /// Database id.
  final int id;

  /// Human readable name.
  final String title;

  /// Nominal value.
  final double faceValue;

  /// ISO currency code of [faceValue].
  final String currency;

  /// Kind of the coin.
  final CoinType coinType;

  /// Series name, if any.
  final String? series;

  /// First year of minting.
  final int minYear;

  /// Last year of minting, if known.
  final int? maxYear;

  /// Metal / alloy description.
  final String? composition;

  /// Weight in grams.
  final double? weightGrams;

  /// Diameter in millimetres.
  final double? diameterMm;

  /// Small obverse picture.
  final String? obverseThumbnailUrl;

  /// Small reverse picture.
  final String? reverseThumbnailUrl;

  /// Pieces of this coin owned by the requesting user; `null` for anonymous
  /// requests (the field is then absent from the JSON).
  final int? ownedQuantity;

  /// Serializes the entry to JSON.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'faceValue': faceValue,
    'currency': currency,
    'coinType': coinType.value,
    'series': series,
    'minYear': minYear,
    'maxYear': maxYear,
    'composition': composition,
    'weightGrams': weightGrams,
    'diameterMm': diameterMm,
    'obverseThumbnailUrl': obverseThumbnailUrl,
    'reverseThumbnailUrl': reverseThumbnailUrl,
    'ownedQuantity': ?ownedQuantity,
  };
}
