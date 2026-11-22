import 'package:shared/shared.dart';

/// Numista `object_type.id` → [CoinType].
///
/// Ids are stable across languages, unlike the names (`Non-circulating
/// coins`...).
const _coinTypesByNumistaId = {
  1: CoinType.standard,
  2: CoinType.circulatingCommemorative,
  3: CoinType.collector,
  5: CoinType.local,
};

/// Converts a Numista type (`GET /types/{id}`) into a [Coin].
Coin coinFromNumista(Map<String, Object?> type) {
  final obverse = type['obverse'] as Map<String, Object?>? ?? const {};
  final reverse = type['reverse'] as Map<String, Object?>? ?? const {};
  final composition = type['composition'] as Map<String, Object?>?;
  final value = type['value'] as Map<String, Object?>?;
  final objectType = type['object_type'] as Map<String, Object?>?;

  return Coin(
    numistaId: type['id'] as int,
    title: type['title'] as String,
    // Local tokens have no nominal value in Numista.
    faceValue: (value?['numeric_value'] as num?)?.toDouble() ?? 0,
    coinType: _coinTypesByNumistaId[objectType?['id']] ?? CoinType.other,
    series: _cleanText(type['series']),
    minYear: type['min_year'] as int,
    maxYear: type['max_year'] as int?,
    composition: _cleanText(composition?['text']),
    weightGrams: (type['weight'] as num?)?.toDouble(),
    diameterMm: (type['size'] as num?)?.toDouble(),
    thicknessMm: (type['thickness'] as num?)?.toDouble(),
    obverseDescription: _cleanText(obverse['description']),
    reverseDescription: _cleanText(reverse['description']),
    obverseImageUrl: obverse['picture'] as String?,
    reverseImageUrl: reverse['picture'] as String?,
    obverseThumbnailUrl: obverse['thumbnail'] as String?,
    reverseThumbnailUrl: reverse['thumbnail'] as String?,
    imageCredit: imageCreditFromNumista(obverse, reverse),
    numistaUrl: type['url'] as String?,
  );
}

/// Builds a picture credit like `Narodowy Bank Polski` or
/// `alitreos (CC BY-NC)` from the obverse / reverse picture metadata.
///
/// Both sides are listed (comma separated) only when their credits differ.
/// Returns `null` when Numista has no copyright info.
String? imageCreditFromNumista(
  Map<String, Object?> obverse,
  Map<String, Object?> reverse,
) {
  String? credit(Map<String, Object?> side) {
    final author = _cleanText(side['picture_copyright']);
    if (author == null) return null;
    final license = _cleanText(side['picture_license_name']);
    return license == null ? author : '$author ($license)';
  }

  final credits = {credit(obverse), credit(reverse)}.nonNulls;
  return credits.isEmpty ? null : credits.join(', ');
}

/// Numista texts may contain simple HTML tags; store plain text only.
String? _cleanText(Object? value) {
  if (value is! String) return null;
  final text = value.replaceAll(RegExp(r'<[^>]*>'), '').trim();
  return text.isEmpty ? null : text;
}
