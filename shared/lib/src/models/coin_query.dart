import 'coin_type.dart';

/// Field the catalogue can be sorted by.
enum CoinSortField {
  /// Coin title.
  title('title'),

  /// First minting year.
  year('year'),

  /// Nominal value.
  faceValue('faceValue'),

  /// Weight in grams.
  weight('weight'),

  /// Diameter in millimetres.
  diameter('diameter'),

  /// Earliest acquisition day (collection only).
  acquiredOn('acquiredOn', collectionOnly: true),

  /// Total price paid (collection only).
  pricePaid('pricePaid', collectionOnly: true),

  /// Number of pieces owned (collection only).
  quantity('quantity', collectionOnly: true);

  const CoinSortField(this.value, {this.collectionOnly = false});

  /// Whether the field makes sense only for `/me/collection`.
  final bool collectionOnly;

  /// Value used in the `sort` query parameter.
  final String value;
}

/// Sort direction.
enum SortOrder {
  /// Ascending.
  asc,

  /// Descending.
  desc,
}

/// Thrown by [CoinQuery.fromQueryParameters] for invalid parameters.
class CoinQueryException implements Exception {
  /// Creates the exception with per-parameter messages.
  const CoinQueryException(this.fieldErrors);

  /// Parameter name → message.
  final Map<String, String> fieldErrors;

  @override
  String toString() => 'CoinQueryException($fieldErrors)';
}

/// Search, filter, sort and pagination parameters of the catalogue.
///
/// One definition of parameter names and defaults for both the backend
/// (parsing requests) and the app (building URLs).
class CoinQuery {
  /// Creates a query; unset values mean "no filter".
  const CoinQuery({
    this.q,
    this.type,
    this.series,
    this.composition,
    this.faceValue,
    this.minYear,
    this.maxYear,
    this.sort = CoinSortField.title,
    this.order = SortOrder.asc,
    this.page = 1,
    this.pageSize = defaultPageSize,
  });

  /// Parses and validates query [params].
  ///
  /// Collects every problem and throws one [CoinQueryException]. [collection]
  /// allows the collection-only sort fields (`acquiredOn`, `pricePaid`,
  /// `quantity`).
  factory CoinQuery.fromQueryParameters(
    Map<String, String> params, {
    bool collection = false,
  }) {
    final errors = <String, String>{};

    String? text(String key) {
      final v = params[key]?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    int? integer(String key, {required int min, required int max}) {
      final v = text(key);
      if (v == null) return null;
      final n = int.tryParse(v);
      if (n == null) {
        errors[key] = 'Must be a whole number.';
      } else if (n < min || n > max) {
        errors[key] = 'Must be between $min and $max.';
        return null;
      }
      return n;
    }

    final q = text('q');
    if (q != null && q.length > maxSearchLength) {
      errors['q'] = 'Must be at most $maxSearchLength characters.';
    }

    CoinType? type;
    final typeText = text('type');
    if (typeText != null) {
      type = CoinType.values.where((t) => t.value == typeText).firstOrNull;
      if (type == null) errors['type'] = 'Unknown coin type.';
    }

    double? faceValue;
    final faceText = text('faceValue');
    if (faceText != null) {
      faceValue = double.tryParse(faceText);
      if (faceValue == null || !faceValue.isFinite) {
        faceValue = null;
        errors['faceValue'] = 'Must be a number.';
      }
    }

    var sort = CoinSortField.title;
    final sortText = text('sort');
    if (sortText != null) {
      final found = CoinSortField.values
          .where(
            (s) => s.value == sortText && (collection || !s.collectionOnly),
          )
          .firstOrNull;
      if (found == null) {
        errors['sort'] = 'Unknown sort field.';
      } else {
        sort = found;
      }
    }

    var order = SortOrder.asc;
    final orderText = text('order');
    if (orderText != null) {
      final found = SortOrder.values
          .where((o) => o.name == orderText)
          .firstOrNull;
      if (found == null) {
        errors['order'] = 'Must be asc or desc.';
      } else {
        order = found;
      }
    }

    final minYear = integer('minYear', min: 0, max: 9999);
    final maxYear = integer('maxYear', min: 0, max: 9999);
    if (minYear != null && maxYear != null && minYear > maxYear) {
      errors['minYear'] = 'Must not be greater than maxYear.';
    }
    final page = integer('page', min: 1, max: 1000000);
    final pageSize = integer('pageSize', min: 1, max: maxPageSize);

    if (errors.isNotEmpty) throw CoinQueryException(errors);
    return CoinQuery(
      q: q,
      type: type,
      series: text('series'),
      composition: text('composition'),
      faceValue: faceValue,
      minYear: minYear,
      maxYear: maxYear,
      sort: sort,
      order: order,
      page: page ?? 1,
      pageSize: pageSize ?? defaultPageSize,
    );
  }

  /// Default number of items per page.
  static const defaultPageSize = 24;

  /// Largest allowed page size.
  static const maxPageSize = 100;

  /// Longest allowed search text.
  static const maxSearchLength = 100;

  /// Text searched in title and series.
  final String? q;

  /// Only coins of this type.
  final CoinType? type;

  /// Only coins of this series (exact name).
  final String? series;

  /// Only coins of this composition (exact name).
  final String? composition;

  /// Only coins with this nominal value.
  final double? faceValue;

  /// Only coins minted in or after this year.
  final int? minYear;

  /// Only coins minted in or before this year.
  final int? maxYear;

  /// Sort field.
  final CoinSortField sort;

  /// Sort direction.
  final SortOrder order;

  /// 1-based page number.
  final int page;

  /// Items per page (1–[maxPageSize]).
  final int pageSize;

  /// Zero-based row offset of [page].
  int get offset => (page - 1) * pageSize;

  /// Returns a copy with another [page] and/or [pageSize].
  CoinQuery copyWith({int? page, int? pageSize}) => CoinQuery(
    q: q,
    type: type,
    series: series,
    composition: composition,
    faceValue: faceValue,
    minYear: minYear,
    maxYear: maxYear,
    sort: sort,
    order: order,
    page: page ?? this.page,
    pageSize: pageSize ?? this.pageSize,
  );

  /// Two queries are equal when all their parameters are equal.
  @override
  bool operator ==(Object other) =>
      other is CoinQuery &&
      other.q == q &&
      other.type == type &&
      other.series == series &&
      other.composition == composition &&
      other.faceValue == faceValue &&
      other.minYear == minYear &&
      other.maxYear == maxYear &&
      other.sort == sort &&
      other.order == order &&
      other.page == page &&
      other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(
    q,
    type,
    series,
    composition,
    faceValue,
    minYear,
    maxYear,
    sort,
    order,
    page,
    pageSize,
  );

  /// Normalized parameters; defaults are always included so equal queries give
  /// equal maps (usable as a cache key).
  Map<String, String> toQueryParameters() => {
    'q': ?q,
    'type': ?type?.value,
    'series': ?series,
    'composition': ?composition,
    'faceValue': ?faceValue?.toString(),
    'minYear': ?minYear?.toString(),
    'maxYear': ?maxYear?.toString(),
    'sort': sort.value,
    'order': order.name,
    'page': '$page',
    'pageSize': '$pageSize',
  };
}
