import 'catalog_coin.dart';

/// One entry ("batch") of a user's collection: a purchase or a find of
/// [quantity] pieces of one coin.
///
/// The same coin may have several entries.
class CollectionItem {
  /// Creates an item.
  const CollectionItem({
    required this.id,
    required this.coinId,
    required this.quantity,
    this.acquiredOn,
    this.pricePaidMinor,
    this.currency = 'PLN',
    this.notes,
  });

  /// Parses the JSON produced by [toJson].
  factory CollectionItem.fromJson(Map<String, Object?> json) => CollectionItem(
    id: json['id'] as int,
    coinId: json['coinId'] as int,
    quantity: json['quantity'] as int,
    acquiredOn: parseDate(json['acquiredOn'] as String?),
    pricePaidMinor: json['pricePaidMinor'] as int?,
    currency: json['currency'] as String? ?? 'PLN',
    notes: json['notes'] as String?,
  );

  /// Database id.
  final int id;

  /// Id of the coin in the catalogue.
  final int coinId;

  /// Number of pieces (1–9999).
  final int quantity;

  /// Day the coin was acquired (time of day is ignored).
  final DateTime? acquiredOn;

  /// Total price paid for the whole entry in minor units (grosze), so no
  /// floating point is involved.
  final int? pricePaidMinor;

  /// ISO currency code of [pricePaidMinor].
  final String currency;

  /// Free text note, rendered as plain text (never HTML).
  final String? notes;

  /// Serializes the item; the date is sent as `YYYY-MM-DD`.
  Map<String, Object?> toJson() => {
    'id': id,
    'coinId': coinId,
    'quantity': quantity,
    'acquiredOn': formatDate(acquiredOn),
    'pricePaidMinor': pricePaidMinor,
    'currency': currency,
    'notes': notes,
  };
}

/// Body of `POST /me/collection/items` and `PUT /me/collection/items/{id}`.
class CollectionItemRequest {
  /// Creates a request.
  const CollectionItemRequest({
    this.coinId,
    this.quantity,
    this.acquiredOn,
    this.pricePaidMinor,
    this.notes,
    this.typeErrors = const {},
  });

  /// Parses a request body without throwing: fields of the wrong type are
  /// left `null` and reported in [typeErrors].
  factory CollectionItemRequest.fromJson(Map<String, Object?> json) {
    final errors = <String, String>{};

    int? integer(String key) {
      final v = json[key];
      if (v == null) return null;
      if (v is int) return v;
      errors[key] = 'Must be a whole number.';
      return null;
    }

    DateTime? date;
    final rawDate = json['acquiredOn'];
    if (rawDate != null) {
      date = rawDate is String ? parseDate(rawDate) : null;
      if (date == null) errors['acquiredOn'] = 'Must be a date (YYYY-MM-DD).';
    }

    String? notes;
    final rawNotes = json['notes'];
    if (rawNotes is String) {
      notes = rawNotes;
    } else if (rawNotes != null) {
      errors['notes'] = 'Must be text.';
    }

    return CollectionItemRequest(
      coinId: integer('coinId'),
      quantity: integer('quantity'),
      acquiredOn: date,
      pricePaidMinor: integer('pricePaidMinor'),
      notes: notes,
      typeErrors: errors,
    );
  }

  /// Coin to add (required).
  final int? coinId;

  /// Number of pieces (required).
  final int? quantity;

  /// Acquisition day, optional.
  final DateTime? acquiredOn;

  /// Total price in grosze, optional.
  final int? pricePaidMinor;

  /// Note, optional.
  final String? notes;

  /// Fields that had the wrong JSON type, by field name.
  final Map<String, String> typeErrors;

  /// Serializes the request to JSON.
  Map<String, Object?> toJson() => {
    'coinId': coinId,
    'quantity': quantity,
    'acquiredOn': formatDate(acquiredOn),
    'pricePaidMinor': pricePaidMinor,
    'notes': notes,
  };
}

/// A coin in the user's collection with totals over all of its entries.
class CollectionEntry {
  /// Creates an entry.
  const CollectionEntry({
    required this.coin,
    required this.totalQuantity,
    required this.totalSpentMinor,
    this.earliestAcquiredOn,
  });

  /// Parses the JSON produced by [toJson].
  factory CollectionEntry.fromJson(Map<String, Object?> json) =>
      CollectionEntry(
        coin: CatalogCoin.fromJson((json['coin'] as Map).cast()),
        totalQuantity: json['totalQuantity'] as int,
        totalSpentMinor: json['totalSpentMinor'] as int,
        earliestAcquiredOn: parseDate(json['earliestAcquiredOn'] as String?),
      );

  /// The coin.
  final CatalogCoin coin;

  /// Pieces owned over all entries.
  final int totalQuantity;

  /// Sum of prices of all entries, in grosze (entries without price count 0).
  final int totalSpentMinor;

  /// Earliest acquisition day among the entries, if any is known.
  final DateTime? earliestAcquiredOn;

  /// Serializes the entry to JSON.
  Map<String, Object?> toJson() => {
    'coin': coin.toJson(),
    'totalQuantity': totalQuantity,
    'totalSpentMinor': totalSpentMinor,
    'earliestAcquiredOn': formatDate(earliestAcquiredOn),
  };
}

/// Summary numbers of a collection.
class CollectionStats {
  /// Creates the stats.
  const CollectionStats({
    required this.uniqueCoins,
    required this.totalQuantity,
    required this.totalSpentMinor,
    required this.completedSeries,
  });

  /// Parses the JSON produced by [toJson].
  factory CollectionStats.fromJson(Map<String, Object?> json) =>
      CollectionStats(
        uniqueCoins: json['uniqueCoins'] as int,
        totalQuantity: json['totalQuantity'] as int,
        totalSpentMinor: json['totalSpentMinor'] as int,
        completedSeries: json['completedSeries'] as int,
      );

  /// Number of different coins owned.
  final int uniqueCoins;

  /// Number of pieces owned.
  final int totalQuantity;

  /// Total money spent, in grosze.
  final int totalSpentMinor;

  /// Number of series of which the user owns every coin.
  final int completedSeries;

  /// Serializes the stats to JSON.
  Map<String, Object?> toJson() => {
    'uniqueCoins': uniqueCoins,
    'totalQuantity': totalQuantity,
    'totalSpentMinor': totalSpentMinor,
    'completedSeries': completedSeries,
  };
}

/// Parses a `YYYY-MM-DD` string into a date, or `null` when [text] is `null`
/// or not a valid calendar date.
DateTime? parseDate(String? text) {
  if (text == null) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (match == null) return null;
  final y = int.parse(match[1]!);
  final m = int.parse(match[2]!);
  final d = int.parse(match[3]!);
  final date = DateTime.utc(y, m, d);
  // Rejects overflowing days such as 2026-02-31.
  return date.year == y && date.month == m && date.day == d ? date : null;
}

/// Formats [date] as `YYYY-MM-DD` (`null` stays `null`).
String? formatDate(DateTime? date) => date == null
    ? null
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
