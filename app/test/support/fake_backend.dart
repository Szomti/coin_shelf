import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared/shared.dart';

import 'app_harness.dart';

/// In-memory stand-in for the API with a catalogue and a collection.
///
/// Answers like the real backend for the endpoints the app uses, so tests can
/// follow a change through every screen. Set [failNext] to make the next
/// request to a collection item endpoint fail.
class FakeBackend {
  /// Creates the backend with [coins] and optional starting [items].
  FakeBackend({List<Coin>? coins, List<CollectionItem>? items})
    : coins = coins ?? [_coin(7, 'Coin 7', series: 'Polish Kings')],
      items = [...?items] {
    _nextId = this.items.fold(0, (m, i) => i.id > m ? i.id : m) + 1;
  }

  /// Catalogue.
  final List<Coin> coins;

  /// Collection entries of the signed-in user.
  final List<CollectionItem> items;

  /// Failure to return for the next item write (`POST`, `PUT`, `DELETE`).
  ({int status, Map<String, Object?> body})? failNext;

  /// Failure to return for `GET /me/collection/stats`.
  int? statsStatus;

  int _nextId = 1;

  /// The API facade to inject into the app.
  late final FakeApi api = FakeApi(_handle);

  /// Creates a coin for the catalogue.
  static Coin coin(int id, String title, {String? series}) =>
      _coin(id, title, series: series);

  static Coin _coin(int id, String title, {String? series}) => Coin(
    id: id,
    title: title,
    faceValue: 2,
    coinType: CoinType.circulatingCommemorative,
    series: series,
    minYear: 2000,
    maxYear: 2001,
    composition: 'Nordic gold',
  );

  /// Creates an entry for [coinId].
  static CollectionItem item(
    int id,
    int coinId,
    int quantity, {
    int? price,
    DateTime? date,
    String? notes,
  }) => CollectionItem(
    id: id,
    coinId: coinId,
    quantity: quantity,
    acquiredOn: date,
    pricePaidMinor: price,
    notes: notes,
  );

  /// Entries of one coin.
  List<CollectionItem> itemsOf(int coinId) => [
    for (final i in items)
      if (i.coinId == coinId) i,
  ];

  int _owned(int coinId) => itemsOf(coinId).fold(0, (s, i) => s + i.quantity);

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    final signedIn = request.headers.containsKey('Authorization');

    if (path == '/coins/filters') return jsonResponse(filtersJson());
    if (path == '/coins') {
      return jsonResponse(
        pageJson([
          for (final c in coins)
            CatalogCoin.fromCoin(
              c,
              ownedQuantity: signedIn ? _owned(c.id!) : null,
            ),
        ]),
      );
    }
    final coinMatch = RegExp(r'^/coins/(\d+)$').firstMatch(path);
    if (coinMatch != null) {
      final id = int.parse(coinMatch.group(1)!);
      final coin = coins.where((c) => c.id == id).firstOrNull;
      if (coin == null) return jsonResponse({'message': 'Not found'}, 404);
      return jsonResponse(
        CoinDetail(coin, myItems: signedIn ? itemsOf(id) : null).toJson(),
      );
    }
    if (path == '/me/series') return _seriesList(request.url.queryParameters);
    if (path == '/me/series/coins') {
      return _seriesCoins(request.url.queryParameters);
    }
    if (path == '/me/collection') {
      final entries = [
        for (final c in coins)
          if (itemsOf(c.id!).isNotEmpty) _entry(c),
      ];
      return jsonResponse(
        Page<CollectionEntry>(
          items: entries,
          page: 1,
          pageSize: 24,
          totalItems: entries.length,
        ).toJson((e) => e.toJson()),
      );
    }
    if (path == '/me/collection/stats') {
      if (statsStatus != null) {
        return jsonResponse({'message': 'x'}, statsStatus!);
      }
      return jsonResponse(
        CollectionStats(
          uniqueCoins: {for (final i in items) i.coinId}.length,
          totalQuantity: items.fold(0, (s, i) => s + i.quantity),
          totalSpentMinor: items.fold(0, (s, i) => s + (i.pricePaidMinor ?? 0)),
          completedSeries: 0,
        ).toJson(),
      );
    }
    if (path.startsWith('/me/collection/items')) return _writeItem(request);
    return jsonResponse({'message': 'Not found'}, 404);
  }

  List<Coin> _coinsOfSeries(String name) => [
    for (final c in coins)
      if (c.series == name) c,
  ];

  http.Response _seriesList(Map<String, String> params) {
    final names = {
      for (final c in coins)
        if (c.series != null) c.series!,
    };
    var list = [
      for (final name in names)
        SeriesProgress(
          name: name,
          totalCoins: _coinsOfSeries(name).length,
          ownedCoins: _coinsOfSeries(name)
              .where((c) => _owned(c.id!) > 0)
              .length,
        ),
    ];
    final q = params['q']?.toLowerCase();
    if (q != null) {
      list = [
        for (final s in list)
          if (s.name.toLowerCase().contains(q)) s,
      ];
    }
    if ((params['scope'] ?? 'owned') == 'owned') {
      list = [
        for (final s in list)
          if (s.ownedCoins > 0) s,
      ];
    }
    if (params['sort'] == 'name') {
      list.sort((a, b) => a.name.compareTo(b.name));
    } else {
      list.sort((a, b) {
        final byPercent = b.percent.compareTo(a.percent);
        return byPercent != 0 ? byPercent : a.name.compareTo(b.name);
      });
    }
    return jsonResponse([for (final s in list) s.toJson()]);
  }

  http.Response _seriesCoins(Map<String, String> params) {
    final name = params['name'];
    if (name == null) return jsonResponse({'message': 'name is required'}, 400);
    final inSeries = _coinsOfSeries(name);
    if (inSeries.isEmpty) return jsonResponse({'message': 'Not found'}, 404);
    final status = params['status'] ?? 'missing';
    final filtered = [
      for (final c in inSeries)
        if (status == 'all' || (status == 'owned') == (_owned(c.id!) > 0)) c,
    ];
    final page = int.parse(params['page'] ?? '1');
    final size = int.parse(params['pageSize'] ?? '24');
    final slice = filtered.skip((page - 1) * size).take(size);
    return jsonResponse(
      pageJson(
        [
          for (final c in slice)
            CatalogCoin.fromCoin(c, ownedQuantity: _owned(c.id!)),
        ],
        page: page,
        pageSize: size,
        total: filtered.length,
      ),
    );
  }

  CollectionEntry _entry(Coin coin) {
    final own = itemsOf(coin.id!);
    final dates = [
      for (final i in own)
        if (i.acquiredOn != null) i.acquiredOn!,
    ]..sort();
    return CollectionEntry(
      coin: CatalogCoin.fromCoin(coin),
      totalQuantity: own.fold(0, (s, i) => s + i.quantity),
      totalSpentMinor: own.fold(0, (s, i) => s + (i.pricePaidMinor ?? 0)),
      earliestAcquiredOn: dates.firstOrNull,
    );
  }

  Future<http.Response> _writeItem(http.Request request) async {
    final failure = failNext;
    if (failure != null) {
      failNext = null;
      return jsonResponse(failure.body, failure.status);
    }
    final idMatch = RegExp(r'/items/(\d+)$').firstMatch(request.url.path);
    final id = idMatch == null ? null : int.parse(idMatch.group(1)!);

    switch (request.method) {
      case 'POST':
        final r = CollectionItemRequest.fromJson(
          (jsonDecode(request.body) as Map).cast(),
        );
        final created = CollectionItem(
          id: _nextId++,
          coinId: r.coinId!,
          quantity: r.quantity!,
          acquiredOn: r.acquiredOn,
          pricePaidMinor: r.pricePaidMinor,
          notes: r.notes,
        );
        items.add(created);
        return jsonResponse(created.toJson(), 201);
      case 'PUT':
        final index = items.indexWhere((i) => i.id == id);
        if (index < 0) return jsonResponse({'message': 'Not found'}, 404);
        final r = CollectionItemRequest.fromJson(
          (jsonDecode(request.body) as Map).cast(),
        );
        items[index] = CollectionItem(
          id: id!,
          coinId: items[index].coinId,
          quantity: r.quantity!,
          acquiredOn: r.acquiredOn,
          pricePaidMinor: r.pricePaidMinor,
          notes: r.notes,
        );
        return jsonResponse(items[index].toJson());
      case 'DELETE':
        final before = items.length;
        items.removeWhere((i) => i.id == id);
        return before == items.length
            ? jsonResponse({'message': 'Not found'}, 404)
            : http.Response('', 204);
    }
    return jsonResponse({'message': 'Not found'}, 404);
  }
}
