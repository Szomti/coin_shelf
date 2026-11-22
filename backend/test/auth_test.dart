import 'dart:convert';

import 'package:backend/src/features/auth/login_limiter.dart';
import 'package:backend/src/app.dart';
import 'package:backend/src/features/auth/password_hasher.dart';
import 'package:backend/src/features/auth/token_service.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'fakes.dart';

void main() {
  group('PasswordHasher', () {
    test('verifies the right password only and salts hashes', () {
      const hasher = PasswordHasher(cost: 4);
      final hash = hasher.hash('secret123');
      expect(hash, isNot(contains('secret123')));
      expect(hasher.verify('secret123', hash), isTrue);
      expect(hasher.verify('Secret123', hash), isFalse);
      expect(hasher.hash('secret123'), isNot(hash));
      expect(hasher.verify('x', 'not-a-hash'), isFalse);
    });
  });

  group('TokenService', () {
    test('round-trips the user id', () {
      final tokens = testTokens();
      expect(tokens.verify(tokens.issue(42)), 42);
    });

    test('rejects expired, tampered and foreign tokens', () {
      var now = DateTime(2026, 1, 1);
      final tokens = testTokens(now: () => now);
      final token = tokens.issue(1);
      now = now.add(const Duration(days: 7, seconds: 1));
      expect(tokens.verify(token), isNull);
      now = DateTime(2026, 1, 1);
      expect(tokens.verify('$token-x'), isNull);
      expect(tokens.verify('garbage'), isNull);
      // Signed with a different secret.
      final foreign = TokenService('another-secret-another-secret-xx');
      expect(tokens.verify(foreign.issue(1)), isNull);
    });
  });

  group('LoginLimiter', () {
    test('allows 5 attempts per minute per key', () {
      var now = DateTime(2026);
      final limiter = LoginLimiter(now: () => now);
      for (var i = 0; i < 5; i++) {
        expect(limiter.tryAcquire('a'), isTrue);
      }
      expect(limiter.tryAcquire('a'), isFalse);
      expect(limiter.tryAcquire('b'), isTrue);
      now = now.add(const Duration(minutes: 1));
      expect(limiter.tryAcquire('a'), isTrue);
    });
  });

  group('auth endpoints', () {
    late FakeUserRepository users;
    late Handler handler;
    late LoginLimiter limiter;

    setUp(() {
      users = FakeUserRepository();
      limiter = LoginLimiter();
      handler = buildHandler(
        testDeps(
          CoinService(CountingRepository()),
          users: users,
          limiter: limiter,
        ),
        log: (_) {},
      );
    });

    Future<Response> send(
      String method,
      String path, {
      Object? body,
      Map<String, String>? headers,
    }) => Future.sync(
      () => handler(
        Request(
          method,
          Uri.parse('http://localhost$path'),
          body: body is String ? body : (body == null ? '' : jsonEncode(body)),
          headers: headers,
        ),
      ),
    );

    Future<Map<String, Object?>> json(Response r) async =>
        jsonDecode(await r.readAsString()) as Map<String, Object?>;

    final registerBody = {
      'email': 'Ann@Example.com',
      'password': 'passw0rd!',
      'displayName': 'Ann',
    };

    test('register returns 201 with token and no password hash', () async {
      final r = await send('POST', '/auth/register', body: registerBody);
      expect(r.statusCode, 201);
      expect(r.headers['cache-control'], 'no-store');
      final text = await r.readAsString();
      expect(text, isNot(contains('hash')));
      expect(text, isNot(contains('passw0rd')));
      final body = jsonDecode(text) as Map;
      expect(body['token'], isNotEmpty);
      expect((body['user'] as Map)['email'], 'Ann@Example.com');
      expect(users.records.single.passwordHash, startsWith(r'$2'));
    });

    test('register validates every field (400)', () async {
      final r = await send(
        'POST',
        '/auth/register',
        body: {'email': 'nope', 'password': 'short', 'displayName': 5},
      );
      expect(r.statusCode, 400);
      expect(
        (await json(r))['fieldErrors'],
        allOf(
          containsPair('email', anything),
          containsPair('password', anything),
          containsPair('displayName', anything),
        ),
      );
    });

    test('register rejects bad JSON (400)', () async {
      expect(
        (await send('POST', '/auth/register', body: '{bad')).statusCode,
        400,
      );
      expect(
        (await send('POST', '/auth/register', body: '[]')).statusCode,
        400,
      );
    });

    test('register returns 409 for a taken email, ignoring case', () async {
      await send('POST', '/auth/register', body: registerBody);
      final r = await send(
        'POST',
        '/auth/register',
        body: {...registerBody, 'email': 'ann@example.com'},
      );
      expect(r.statusCode, 409);
    });

    test('login returns 200, then /auth/me works with the token', () async {
      await send('POST', '/auth/register', body: registerBody);
      final login = await send(
        'POST',
        '/auth/login',
        body: {'email': 'ann@example.com', 'password': 'passw0rd!'},
      );
      expect(login.statusCode, 200);
      final token = (await json(login))['token'] as String;
      final me = await send(
        'GET',
        '/auth/me',
        headers: {'authorization': 'Bearer $token'},
      );
      expect(me.statusCode, 200);
      expect((await json(me))['displayName'], 'Ann');
      expect(me.headers['cache-control'], 'no-store');
    });

    test(
      'login gives the same 401 for wrong password and unknown email',
      () async {
        await send('POST', '/auth/register', body: registerBody);
        final wrongPassword = await send(
          'POST',
          '/auth/login',
          body: {'email': 'ann@example.com', 'password': 'wrong-pass1'},
        );
        final unknownEmail = await send(
          'POST',
          '/auth/login',
          body: {'email': 'who@example.com', 'password': 'wrong-pass1'},
        );
        expect(wrongPassword.statusCode, 401);
        expect(unknownEmail.statusCode, 401);
        expect(await json(wrongPassword), await json(unknownEmail));
      },
    );

    test('login requires both fields (400)', () async {
      final r = await send('POST', '/auth/login', body: {'email': ''});
      expect(r.statusCode, 400);
    });

    test('login is limited to 5 attempts per minute (429)', () async {
      final bad = {'email': 'ann@example.com', 'password': 'wrong-pass1'};
      for (var i = 0; i < 5; i++) {
        expect((await send('POST', '/auth/login', body: bad)).statusCode, 401);
      }
      expect((await send('POST', '/auth/login', body: bad)).statusCode, 429);
    });

    test('/auth/me returns 401 without or with a bad token', () async {
      expect((await send('GET', '/auth/me')).statusCode, 401);
      final r = await send(
        'GET',
        '/auth/me',
        headers: {'authorization': 'Bearer garbage'},
      );
      expect(r.statusCode, 401);
    });

    test('catalogue stays public and is no-store when authenticated', () async {
      final reg = await send('POST', '/auth/register', body: registerBody);
      final token = (await json(reg))['token'] as String;
      final anon = await send('GET', '/coins/filters');
      expect(anon.statusCode, 200);
      expect(anon.headers['cache-control'], contains('public'));
      final authed = await send(
        'GET',
        '/coins/filters',
        headers: {'authorization': 'Bearer $token'},
      );
      expect(authed.statusCode, 200);
      expect(authed.headers['cache-control'], 'no-store');
    });
  });
}
