import 'coin_type.dart';

/// A coin type in the catalogue (e.g. one specific 2 zł commemorative issue).
///
/// Shared between the backend (DB rows, JSON responses) and the Flutter app
/// (parsing API responses), so both sides agree on the same JSON shape.
class Coin {
  /// Creates a coin. [id] is `null` until the coin is stored in the database.
  const Coin({
    this.id,
    this.numistaId,
    required this.title,
    required this.faceValue,
    this.currency = 'PLN',
    required this.coinType,
    this.series,
    required this.minYear,
    this.maxYear,
    this.composition,
    this.weightGrams,
    this.diameterMm,
    this.thicknessMm,
    this.obverseDescription,
    this.reverseDescription,
    this.obverseImageUrl,
    this.reverseImageUrl,
    this.obverseThumbnailUrl,
    this.reverseThumbnailUrl,
    this.imageCredit,
    this.numistaUrl,
  });

  /// Database id, `null` for coins that were not saved yet.
  final int? id;

  /// Id of the type in the Numista catalogue, if the coin was imported from it.
  final int? numistaId;

  /// Human readable name, e.g. `2 Zlotys (Year 2000)`.
  final String title;

  /// Nominal value, e.g. `2` for 2 zł.
  final double faceValue;

  /// ISO currency code of [faceValue].
  final String currency;

  /// Circulating / commemorative / collector...
  final CoinType coinType;

  /// Name of the series the coin belongs to, e.g. `Polish Kings and Princes`.
  final String? series;

  /// First year the coin was minted.
  final int minYear;

  /// Last year the coin was minted, `null` when unknown or still in production.
  final int? maxYear;

  /// Metal / alloy description, e.g. `Nordic gold`.
  final String? composition;

  /// Weight in grams.
  final double? weightGrams;

  /// Diameter in millimetres.
  final double? diameterMm;

  /// Thickness in millimetres.
  final double? thicknessMm;

  /// Description of the obverse (front) side.
  final String? obverseDescription;

  /// Description of the reverse (back) side.
  final String? reverseDescription;

  /// URL of the obverse picture.
  final String? obverseImageUrl;

  /// URL of the reverse picture.
  final String? reverseImageUrl;

  /// Small (about 180 px) obverse picture for lists.
  final String? obverseThumbnailUrl;

  /// Small (about 180 px) reverse picture for lists.
  final String? reverseThumbnailUrl;

  /// Author / license of the pictures, to be shown next to them.
  final String? imageCredit;

  /// Link to the coin page on Numista.
  final String? numistaUrl;

  /// Parses a coin from the JSON produced by [toJson].
  factory Coin.fromJson(Map<String, Object?> json) => Coin(
    id: json['id'] as int?,
    numistaId: json['numistaId'] as int?,
    title: json['title'] as String,
    faceValue: (json['faceValue'] as num).toDouble(),
    currency: json['currency'] as String? ?? 'PLN',
    coinType: CoinType.fromValue(json['coinType'] as String?),
    series: json['series'] as String?,
    minYear: json['minYear'] as int,
    maxYear: json['maxYear'] as int?,
    composition: json['composition'] as String?,
    weightGrams: (json['weightGrams'] as num?)?.toDouble(),
    diameterMm: (json['diameterMm'] as num?)?.toDouble(),
    thicknessMm: (json['thicknessMm'] as num?)?.toDouble(),
    obverseDescription: json['obverseDescription'] as String?,
    reverseDescription: json['reverseDescription'] as String?,
    obverseImageUrl: json['obverseImageUrl'] as String?,
    reverseImageUrl: json['reverseImageUrl'] as String?,
    obverseThumbnailUrl: json['obverseThumbnailUrl'] as String?,
    reverseThumbnailUrl: json['reverseThumbnailUrl'] as String?,
    imageCredit: json['imageCredit'] as String?,
    numistaUrl: json['numistaUrl'] as String?,
  );

  /// Serializes the coin to JSON (used in REST responses and requests).
  Map<String, Object?> toJson() => {
    'id': id,
    'numistaId': numistaId,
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
    'thicknessMm': thicknessMm,
    'obverseDescription': obverseDescription,
    'reverseDescription': reverseDescription,
    'obverseImageUrl': obverseImageUrl,
    'reverseImageUrl': reverseImageUrl,
    'obverseThumbnailUrl': obverseThumbnailUrl,
    'reverseThumbnailUrl': reverseThumbnailUrl,
    'imageCredit': imageCredit,
    'numistaUrl': numistaUrl,
  };

  @override
  String toString() => 'Coin($title, $minYear)';
}
