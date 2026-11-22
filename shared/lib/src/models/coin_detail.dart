import 'coin.dart';
import 'collection.dart';

/// Full description of one coin, returned by `GET /coins/{id}`.
///
/// Flat JSON with the same fields as [Coin], plus [myItems] for requests with
/// a valid token.
class CoinDetail {
  /// Wraps [coin], which must be stored in the database (have an id).
  const CoinDetail(this.coin, {this.myItems});

  /// Parses the JSON produced by [toJson].
  factory CoinDetail.fromJson(Map<String, Object?> json) => CoinDetail(
    Coin.fromJson(json),
    myItems: json['myItems'] == null
        ? null
        : [
            for (final item in json['myItems'] as List)
              CollectionItem.fromJson((item as Map).cast()),
          ],
  );

  /// The coin data.
  final Coin coin;

  /// The requesting user's collection entries of this coin; `null` for
  /// anonymous requests (the field is then absent from the JSON).
  final List<CollectionItem>? myItems;

  /// Serializes the detail to JSON.
  Map<String, Object?> toJson() => {
    ...coin.toJson(),
    if (myItems != null) 'myItems': [for (final i in myItems!) i.toJson()],
  };
}
