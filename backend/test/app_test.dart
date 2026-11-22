import 'dart:convert';

import 'package:backend/src/app.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// In-memory repository: remembers the last query and serves fixed data.
class FakeCoinRepository implements CoinRepository {
  CoinQuery? lastQuery;
  final coin = const Coin(
    id: 7,
    title: '2 Zlotys',
    faceValue: 2,
    coinType: CoinType.circulatingCommemorative,
    minYear: 2000,
  );

  @override
  Future<Page<CatalogCoin>> search(CoinQuery query) async {
    lastQuery = query;
    return Page(
      items: [CatalogCoin.fromCoin(coin)],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: 1,
    );
  }

  @override
  Future<CatalogFilters> filters() async => const CatalogFilters(
    types: [CoinType.standard],
    series: ['Kings'],
    compositions: ['Nordic gold'],
    faceValues: [1, 2],
    minYear: 1995,
    maxYear: 2026,
  );

  @override
  Future<Coin?> findById(int id) async => id == coin.id ? coin : null;
}

void main() {
  late FakeCoinRepository repository;
  late Handler handler;

  setUp(() {
    repository = FakeCoinRepository();
    handler = buildHandler(
      AppDependencies(
        coinService: CoinService(repository),
        corsOrigin: 'http://localhost:5000',
      ),
      log: (_) {},
    );
  });

  Future<Response> get(String path, {Map<String, String>? headers}) =>
      Future.sync(
        () => handler(
          Request('GET', Uri.parse('http://localhost$path'), headers: headers),
        ),
      );

  Future<Map<String, Object?>> jsonBody(Response r) async =>
      jsonDecode(await r.readAsString()) as Map<String, Object?>;

  group('GET /coins', () {
    test('returns 200 with a page and parses the query', () async {
      final response = await get('/coins?q=king&sort=year&order=desc&page=2');
      expect(response.statusCode, 200);
      expect(
        response.headers['content-type'],
        'application/json; charset=utf-8',
      );
      final body = await jsonBody(response);
      expect(body['totalItems'], 1);
      expect(body['totalPages'], 1);
      expect((body['items'] as List).single, containsPair('id', 7));
      expect(repository.lastQuery!.q, 'king');
      expect(repository.lastQuery!.sort, CoinSortField.year);
      expect(repository.lastQuery!.order, SortOrder.desc);
      expect(repository.lastQuery!.page, 2);
    });

    test('works with a trailing slash too', () async {
      expect((await get('/coins/')).statusCode, 200);
    });

    test('returns 400 with field errors for bad parameters', () async {
      final response = await get('/coins?sort=nope&pageSize=500&type=x');
      expect(response.statusCode, 400);
      final body = await jsonBody(response);
      expect(
        (body['fieldErrors'] as Map).keys,
        containsAll(['sort', 'pageSize', 'type']),
      );
    });
  });

  group('GET /coins/filters', () {
    test('returns 200', () async {
      final response = await get('/coins/filters');
      expect(response.statusCode, 200);
      expect((await jsonBody(response))['series'], ['Kings']);
    });
  });

  group('GET /coins/{id}', () {
    test('returns 200 with the coin', () async {
      final response = await get('/coins/7');
      expect(response.statusCode, 200);
      expect((await jsonBody(response))['title'], '2 Zlotys');
    });

    test('returns 404 for an unknown id', () async {
      final response = await get('/coins/999');
      expect(response.statusCode, 404);
      expect((await jsonBody(response))['message'], 'Coin not found');
    });

    test('returns 400 when id is not a number', () async {
      final response = await get('/coins/abc');
      expect(response.statusCode, 400);
      expect(
        (await jsonBody(response))['fieldErrors'],
        containsPair('id', anything),
      );
    });
  });

  group('cross-cutting', () {
    test('unknown route returns a JSON 404', () async {
      final response = await get('/nope');
      expect(response.statusCode, 404);
      expect((await jsonBody(response))['message'], 'Route not found');
    });

    test('adds security and CORS headers, also on errors', () async {
      final response = await get('/coins/999');
      expect(response.headers['x-content-type-options'], 'nosniff');
      expect(response.headers['x-frame-options'], 'DENY');
      expect(response.headers['referrer-policy'], 'no-referrer');
      expect(
        response.headers['access-control-allow-origin'],
        'http://localhost:5000',
      );
    });

    test('answers OPTIONS pre-flight with 204', () async {
      final response = await handler(
        Request('OPTIONS', Uri.parse('http://localhost/coins')),
      );
      expect(response.statusCode, 204);
    });

    test('rejects an oversized body with 413', () async {
      final response = await handler(
        Request(
          'POST',
          Uri.parse('http://localhost/coins'),
          body: 'x' * (maxBodyBytes + 1),
        ),
      );
      expect(response.statusCode, 413);
    });
  });
}
