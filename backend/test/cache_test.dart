import 'package:backend/src/app.dart';
import 'package:backend/src/core/cache/ttl_cache.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class CountingRepository implements CoinRepository {
  int searches = 0;
  int filterCalls = 0;
  int finds = 0;

  @override
  Future<Page<CatalogCoin>> search(CoinQuery query) async {
    searches++;
    return Page(
      items: const [],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: 0,
    );
  }

  @override
  Future<CatalogFilters> filters() async {
    filterCalls++;
    return const CatalogFilters(
      types: [],
      series: [],
      compositions: [],
      faceValues: [],
    );
  }

  @override
  Future<Coin?> findById(int id) async {
    finds++;
    return id == 1
        ? const Coin(
            id: 1,
            title: 'x',
            faceValue: 1,
            coinType: CoinType.standard,
            minYear: 2000,
          )
        : null;
  }
}

void main() {
  group('TtlCache', () {
    late DateTime now;
    setUp(() => now = DateTime(2026));

    TtlCache<String, int> build({int max = 2}) => TtlCache(
      ttl: const Duration(minutes: 1),
      maxEntries: max,
      now: () => now,
    );

    test('returns stored values until the ttl passes', () {
      final cache = build()..set('a', 1);
      expect(cache.get('a'), 1);
      now = now.add(const Duration(seconds: 59));
      expect(cache.get('a'), 1);
      now = now.add(const Duration(seconds: 1));
      expect(cache.get('a'), isNull);
      expect(cache.length, 0);
    });

    test('evicts the least recently used entry', () {
      final cache = build()
        ..set('a', 1)
        ..set('b', 2);
      cache.get('a'); // 'b' is now the oldest
      cache.set('c', 3);
      expect(cache.get('b'), isNull);
      expect(cache.get('a'), 1);
      expect(cache.get('c'), 3);
    });

    test('getOrLoad loads once and does not cache failures', () async {
      final cache = build();
      var loads = 0;
      expect(await cache.getOrLoad('a', () async => ++loads), 1);
      expect(await cache.getOrLoad('a', () async => ++loads), 1);
      await expectLater(
        cache.getOrLoad('b', () async => throw StateError('boom')),
        throwsStateError,
      );
      expect(cache.get('b'), isNull);
    });
  });

  group('CoinService caching', () {
    test('equal queries hit the repository once', () async {
      final repo = CountingRepository();
      final service = CoinService(repo);
      await service.list({'q': 'a', 'page': '1'});
      await service.list({'page': '1', 'q': 'a', 'sort': 'title'});
      expect(repo.searches, 1);
      await service.list({'q': 'b'});
      expect(repo.searches, 2);
    });

    test('filters and details are cached, missing coins are not', () async {
      final repo = CountingRepository();
      final service = CoinService(repo);
      await service.filters();
      await service.filters();
      expect(repo.filterCalls, 1);
      await service.detail(1);
      await service.detail(1);
      expect(repo.finds, 1);
      for (var i = 0; i < 2; i++) {
        await expectLater(service.detail(2), throwsA(anything));
      }
      expect(repo.finds, 3);
    });
  });

  group('HTTP caching headers', () {
    late Handler handler;
    setUp(() {
      handler = buildHandler(
        AppDependencies(coinService: CoinService(CountingRepository())),
        log: (_) {},
      );
    });

    Future<Response> get(String path, [Map<String, String>? headers]) =>
        Future.sync(
          () => handler(
            Request(
              'GET',
              Uri.parse('http://localhost$path'),
              headers: headers,
            ),
          ),
        );

    test('200 has Cache-Control and ETag; matching ETag gives 304', () async {
      final first = await get('/coins/1');
      expect(first.statusCode, 200);
      expect(first.headers['cache-control'], 'public, max-age=300');
      final etag = first.headers['etag']!;
      expect(await first.readAsString(), contains('"title":"x"'));

      final second = await get('/coins/1', {'if-none-match': etag});
      expect(second.statusCode, 304);
      expect(second.headers['etag'], etag);
      expect(await second.readAsString(), isEmpty);

      final stale = await get('/coins/1', {'if-none-match': '"other"'});
      expect(stale.statusCode, 200);
    });

    test('errors are not cacheable', () async {
      final response = await get('/coins/2');
      expect(response.statusCode, 404);
      expect(response.headers, isNot(contains('cache-control')));
      expect(response.headers, isNot(contains('etag')));
    });
  });
}
