import 'dart:convert';

import 'package:backend/src/app.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'fakes.dart';

void main() {
  late FakeSeriesRepository series;
  late Handler handler;
  late String token;

  Future<Response> get(String path, {bool auth = true}) => Future.sync(
    () => handler(
      Request(
        'GET',
        Uri.parse('http://localhost$path'),
        headers: auth ? {'authorization': 'Bearer $token'} : null,
      ),
    ),
  );

  setUp(() async {
    series = FakeSeriesRepository();
    handler = buildHandler(
      testDeps(CoinService(CountingRepository()), series: series),
      log: (_) {},
    );
    final r = await handler(
      Request(
        'POST',
        Uri.parse('http://localhost/auth/register'),
        body: jsonEncode({
          'email': 'a@example.com',
          'password': 'passw0rd1',
          'displayName': 'Test',
        }),
      ),
    );
    token = (jsonDecode(await r.readAsString()) as Map)['token'] as String;
  });

  test('both routes return 401 without a token', () async {
    expect((await get('/me/series', auth: false)).statusCode, 401);
    expect(
      (await get('/me/series/coins?name=Euro', auth: false)).statusCode,
      401,
    );
  });

  group('GET /me/series', () {
    test('returns progress with percent and uses defaults', () async {
      final r = await get('/me/series');
      expect(r.statusCode, 200);
      expect(r.headers['cache-control'], 'no-store');
      final body = jsonDecode(await r.readAsString()) as List;
      expect(body.single, {
        'name': 'Euro',
        'totalCoins': 8,
        'ownedCoins': 3,
        'percent': 37,
      });
      expect(series.lastSort, SeriesSort.progress);
      expect(series.lastScope, SeriesScope.owned);
    });

    test('passes q, sort and scope on', () async {
      await get('/me/series?q=%20eu%20&sort=name&scope=all');
      expect(series.lastQ, 'eu');
      expect(series.lastSort, SeriesSort.name);
      expect(series.lastScope, SeriesScope.all);
    });

    test('returns 400 listing every invalid parameter', () async {
      final r = await get('/me/series?sort=x&scope=y&q=${'a' * 101}');
      expect(r.statusCode, 400);
      expect(
        (jsonDecode(await r.readAsString()) as Map)['fieldErrors'].keys,
        containsAll(['sort', 'scope', 'q']),
      );
    });
  });

  group('GET /me/series/coins', () {
    test('returns a page, missing coins by default', () async {
      final r = await get('/me/series/coins?name=Euro&page=2');
      expect(r.statusCode, 200);
      expect((jsonDecode(await r.readAsString()) as Map)['page'], 2);
      expect(series.lastStatus, SeriesCoinStatus.missing);
    });

    test('400 without name or with bad values', () async {
      for (final path in [
        '/me/series/coins',
        '/me/series/coins?name=',
        '/me/series/coins?name=Euro&status=x',
        '/me/series/coins?name=Euro&page=0',
        '/me/series/coins?name=Euro&pageSize=101',
      ]) {
        expect((await get(path)).statusCode, 400, reason: path);
      }
    });

    test('404 for an unknown series, names may contain a slash', () async {
      expect((await get('/me/series/coins?name=Nope')).statusCode, 404);
      series = FakeSeriesRepository(known: ['A/B']);
      handler = buildHandler(
        testDeps(CoinService(CountingRepository()), series: series),
        log: (_) {},
      );
      expect((await get('/me/series/coins?name=A%2FB')).statusCode, 200);
    });
  });

  test('SeriesProgress.percent rounds down and handles empty', () {
    expect(
      const SeriesProgress(name: 'x', totalCoins: 3, ownedCoins: 2).percent,
      66,
    );
    expect(
      const SeriesProgress(name: 'x', totalCoins: 0, ownedCoins: 0).percent,
      0,
    );
    expect(
      const SeriesProgress(name: 'x', totalCoins: 4, ownedCoins: 4).isComplete,
      isTrue,
    );
  });
}
