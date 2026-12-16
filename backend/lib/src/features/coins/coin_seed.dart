import 'dart:convert';

import 'package:shared/shared.dart';

/// Version of the seed file format written by [encodeCoinSeed].
const coinSeedVersion = 1;

/// Serializes the catalogue to the seed file format (`db/seed/coins.json`).
///
/// The seed lets the catalogue be loaded without a Numista API key. Database
/// ids are left out (the database assigns them); [Coin.numistaId] identifies
/// a coin, so loading the seed again updates rows instead of duplicating them.
/// Every coin is written on its own line to keep git diffs readable.
String encodeCoinSeed(List<Coin> coins) {
  final lines = coins.map((coin) {
    if (coin.numistaId == null) {
      throw ArgumentError.value(coin, 'coins', 'numistaId is required');
    }
    return '    ${jsonEncode(coin.toJson()..remove('id'))}';
  });
  return '{\n'
      '  "version": $coinSeedVersion,\n'
      '  "coins": [\n'
      '${lines.join(',\n')}\n'
      '  ]\n'
      '}\n';
}

/// Parses a seed file written by [encodeCoinSeed].
///
/// Throws a [FormatException] when [source] is not a seed of a supported
/// version or a coin has no `numistaId`.
List<Coin> decodeCoinSeed(String source) {
  final Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (e) {
    throw FormatException('Seed file is not valid JSON: ${e.message}');
  }
  if (json is! Map<String, Object?>) {
    throw const FormatException('Seed file must be a JSON object.');
  }
  if (json['version'] != coinSeedVersion) {
    throw FormatException(
      'Unsupported seed version ${json['version']} '
      '(expected $coinSeedVersion).',
    );
  }
  final items = json['coins'];
  if (items is! List<Object?>) {
    throw const FormatException('Seed file has no "coins" list.');
  }
  return [
    for (final (index, item) in items.indexed) _coinFromSeedItem(item, index),
  ];
}

Coin _coinFromSeedItem(Object? item, int index) {
  if (item is! Map<String, Object?>) {
    throw FormatException('Coin #${index + 1} is not a JSON object.');
  }
  final Coin coin;
  try {
    coin = Coin.fromJson(item);
  } on TypeError catch (e) {
    throw FormatException('Coin #${index + 1} is invalid: $e');
  }
  if (coin.numistaId == null) {
    throw FormatException('Coin #${index + 1} has no numistaId.');
  }
  return coin;
}
