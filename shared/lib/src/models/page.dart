/// One page of a paginated result.
class Page<T> {
  /// Creates a page.
  const Page({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalItems,
  });

  /// Parses the JSON produced by [toJson], decoding items with [itemFromJson].
  static Page<T> fromJson<T>(
    Map<String, Object?> json,
    T Function(Map<String, Object?>) itemFromJson,
  ) => Page(
    items: [
      for (final item in json['items'] as List)
        itemFromJson((item as Map).cast<String, Object?>()),
    ],
    page: json['page'] as int,
    pageSize: json['pageSize'] as int,
    totalItems: json['totalItems'] as int,
  );

  /// Items on this page.
  final List<T> items;

  /// 1-based page number.
  final int page;

  /// Requested page size.
  final int pageSize;

  /// Number of items matching the query across all pages.
  final int totalItems;

  /// Number of pages (0 when there are no items).
  int get totalPages => (totalItems / pageSize).ceil();

  /// Serializes the page, encoding items with [itemToJson].
  Map<String, Object?> toJson(Map<String, Object?> Function(T) itemToJson) => {
    'items': [for (final item in items) itemToJson(item)],
    'page': page,
    'pageSize': pageSize,
    'totalItems': totalItems,
    'totalPages': totalPages,
  };
}
