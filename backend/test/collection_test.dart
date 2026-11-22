import 'dart:convert';

import 'package:backend/src/app.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'fakes.dart';

void main() {
  late FakeCollectionRepository collection;
  late CountingRepository coins;
  late Handler handler;
  late String tokenA;
  late String tokenB;

  Future<Response> send(
    String method,
    String path, {
    String? token,
    Object? body,
  }) => Future.sync(
    () => handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body == null ? '' : (body is String ? body : jsonEncode(body)),
        headers: token == null ? null : {'authorization': 'Bearer $token'},
      ),
    ),
  );

  Future<dynamic> json(Response r) async => jsonDecode(await r.readAsString());

  Future<String> register(String email) async {
    final r = await send(
      'POST',
      '/auth/register',
      body: {'email': email, 'password': 'passw0rd1', 'displayName': 'Test'},
    );
    return (await json(r))['token'] as String;
  }

  setUp(() async {
    collection = FakeCollectionRepository();
    coins = CountingRepository();
    handler = buildHandler(
      testDeps(
        CoinService(coins, collection: collection),
        collection: collection,
        coins: coins,
      ),
      log: (_) {},
    );
    tokenA = await register('a@example.com');
    tokenB = await register('b@example.com');
  });

  final valid = {
    'coinId': 1,
    'quantity': 2,
    'acquiredOn': '2020-05-01',
    'pricePaidMinor': 1250,
    'notes': 'From grandpa',
  };

  group('authorization', () {
    test('every /me/collection route returns 401 without a token', () async {
      for (final (method, path) in [
        ('GET', '/me/collection'),
        ('GET', '/me/collection/stats'),
        ('GET', '/me/collection/items'),
        ('POST', '/me/collection/items'),
        ('PUT', '/me/collection/items/1'),
        ('DELETE', '/me/collection/items/1'),
      ]) {
        expect((await send(method, path)).statusCode, 401, reason: path);
      }
    });
  });

  group('POST /me/collection/items', () {
    test('returns 201 with Location and the item', () async {
      final r = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: valid,
      );
      expect(r.statusCode, 201);
      final body = await json(r);
      expect(r.headers['location'], '/me/collection/items/${body['id']}');
      expect(body['acquiredOn'], '2020-05-01');
      expect(body['pricePaidMinor'], 1250);
    });

    test('accepts only required fields', () async {
      final r = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: {'coinId': 1, 'quantity': 1},
      );
      expect(r.statusCode, 201);
    });

    test('returns 400 with errors for all invalid fields', () async {
      final r = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: {
          'coinId': 'x',
          'quantity': 0,
          'pricePaidMinor': -5,
          'notes': 'n' * 501,
          'acquiredOn': 'yesterday',
        },
      );
      expect(r.statusCode, 400);
      expect(
        (await json(r))['fieldErrors'].keys,
        containsAll([
          'coinId',
          'quantity',
          'pricePaidMinor',
          'notes',
          'acquiredOn',
        ]),
      );
    });

    test('returns 400 for missing fields and bad JSON', () async {
      final empty = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: <String, Object?>{},
      );
      expect(empty.statusCode, 400);
      expect(
        (await json(empty))['fieldErrors'].keys,
        containsAll(['coinId', 'quantity']),
      );
      final bad = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: '{x',
      );
      expect(bad.statusCode, 400);
    });

    test('returns 404 for an unknown coin', () async {
      final r = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: {...valid, 'coinId': 999},
      );
      expect(r.statusCode, 404);
    });

    test('rejects dates in the future and before the coin existed', () async {
      for (final date in ['2026-06-16', '1999-12-31']) {
        final r = await send(
          'POST',
          '/me/collection/items',
          token: tokenA,
          body: {...valid, 'acquiredOn': date},
        );
        expect(r.statusCode, 400, reason: date);
        expect((await json(r))['fieldErrors'], contains('acquiredOn'));
      }
      final today = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: {...valid, 'acquiredOn': '2026-06-15'},
      );
      expect(today.statusCode, 201);
    });
  });

  group('PUT and DELETE', () {
    late int id;
    setUp(() async {
      final r = await send(
        'POST',
        '/me/collection/items',
        token: tokenA,
        body: valid,
      );
      id = (await json(r))['id'] as int;
    });

    test('PUT updates the item (200)', () async {
      final r = await send(
        'PUT',
        '/me/collection/items/$id',
        token: tokenA,
        body: {...valid, 'quantity': 5},
      );
      expect(r.statusCode, 200);
      expect((await json(r))['quantity'], 5);
    });

    test('PUT validates (400)', () async {
      final r = await send(
        'PUT',
        '/me/collection/items/$id',
        token: tokenA,
        body: {...valid, 'quantity': 10000},
      );
      expect(r.statusCode, 400);
    });

    test('a foreign item gives 403, a missing one 404', () async {
      final put = await send(
        'PUT',
        '/me/collection/items/$id',
        token: tokenB,
        body: valid,
      );
      expect(put.statusCode, 403);
      final del = await send(
        'DELETE',
        '/me/collection/items/$id',
        token: tokenB,
      );
      expect(del.statusCode, 403);
      expect(collection.items, hasLength(1));
      final putMissing = await send(
        'PUT',
        '/me/collection/items/999',
        token: tokenA,
        body: valid,
      );
      expect(putMissing.statusCode, 404);
      final delMissing = await send(
        'DELETE',
        '/me/collection/items/999',
        token: tokenA,
      );
      expect(delMissing.statusCode, 404);
    });

    test('non-numeric id gives 400', () async {
      final r = await send('DELETE', '/me/collection/items/abc', token: tokenA);
      expect(r.statusCode, 400);
    });

    test('DELETE returns 204 and removes the item', () async {
      final r = await send('DELETE', '/me/collection/items/$id', token: tokenA);
      expect(r.statusCode, 204);
      expect(collection.items, isEmpty);
    });
  });

  group('reading', () {
    test('GET items lists only own items, filtered by coinId', () async {
      await send('POST', '/me/collection/items', token: tokenA, body: valid);
      await send('POST', '/me/collection/items', token: tokenB, body: valid);
      final mine = await json(
        await send('GET', '/me/collection/items', token: tokenA),
      );
      expect(mine, hasLength(1));
      final none = await json(
        await send('GET', '/me/collection/items?coinId=7', token: tokenA),
      );
      expect(none, isEmpty);
      final bad = await send(
        'GET',
        '/me/collection/items?coinId=x',
        token: tokenA,
      );
      expect(bad.statusCode, 400);
    });

    test('collection accepts its own sorts, the catalogue does not', () async {
      final ok = await send(
        'GET',
        '/me/collection?sort=pricePaid&order=desc',
        token: tokenA,
      );
      expect(ok.statusCode, 200);
      expect(ok.headers['cache-control'], 'no-store');
      expect(collection.lastQuery!.sort.value, 'pricePaid');
      expect((await send('GET', '/coins?sort=pricePaid')).statusCode, 400);
      final bad = await send('GET', '/me/collection?sort=nope', token: tokenA);
      expect(bad.statusCode, 400);
    });

    test('GET stats is scoped to the signed-in user', () async {
      await send('POST', '/me/collection/items', token: tokenA, body: valid);
      final mine = await send('GET', '/me/collection/stats', token: tokenA);
      expect(mine.statusCode, 200);
      expect(await json(mine), containsPair('uniqueCoins', 1));
      final other = await send('GET', '/me/collection/stats', token: tokenB);
      expect(await json(other), containsPair('uniqueCoins', 0));
    });
  });

  group('catalogue with a token', () {
    test('passes the user on and skips the list cache', () async {
      await send('GET', '/coins', token: tokenA);
      await send('GET', '/coins', token: tokenA);
      expect(coins.searches, 2);
      expect(coins.lastUserId, isNotNull);
      await send('GET', '/coins');
      await send('GET', '/coins');
      expect(coins.searches, 3); // anonymous: the second call is cached
      expect(coins.lastUserId, isNull);
    });

    test('coin detail has myItems only for signed-in users', () async {
      await send('POST', '/me/collection/items', token: tokenA, body: valid);
      final anon = await json(await send('GET', '/coins/1'));
      expect(anon, isNot(contains('myItems')));
      final mine = await json(await send('GET', '/coins/1', token: tokenA));
      expect(mine['myItems'], hasLength(1));
      final other = await json(await send('GET', '/coins/1', token: tokenB));
      expect(other['myItems'], isEmpty);
    });
  });
}
