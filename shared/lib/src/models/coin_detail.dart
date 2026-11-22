import 'coin.dart';

/// Full description of one coin, returned by `GET /coins/{id}`.
///
/// Flat JSON with the same fields as [Coin]; later stages add per-user data
/// (the user's collection entries) next to them.
class CoinDetail {
  /// Wraps [coin], which must be stored in the database (have an id).
  const CoinDetail(this.coin);

  /// Parses the JSON produced by [toJson].
  factory CoinDetail.fromJson(Map<String, Object?> json) =>
      CoinDetail(Coin.fromJson(json));

  /// The coin data.
  final Coin coin;

  /// Serializes the detail to JSON.
  Map<String, Object?> toJson() => coin.toJson();
}
