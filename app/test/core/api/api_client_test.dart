import 'dart:convert';

import 'package:coin_shelf/src/core/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ApiClient clientFor(
  MockClientHandler handler, {
  String? token,
  void Function()? onUnauthorized,
}) => ApiClient(
  client: MockClient(handler),
  baseUrl: 'http://api.test',
  tokenProvider: () => token,
  onUnauthorized: onUnauthorized,
);

http.Response json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Future<ApiException> failure(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e;
  }
  fail('Expected an ApiException');
}

void main() {
  test('sends the Bearer token and query parameters', () async {
    late http.Request seen;
    final client = clientFor((request) async {
      seen = request;
      return json(200, {'ok': true});
    }, token: 'abc');

    final body = await client.get('/coins', query: {'q': 'złoty', 'page': '2'});

    expect(body, {'ok': true});
    expect(seen.headers['Authorization'], 'Bearer abc');
    expect(seen.url.path, '/coins');
    expect(seen.url.queryParameters, {'q': 'złoty', 'page': '2'});
  });

  test('omits Authorization for guests', () async {
    late http.Request seen;
    final client = clientFor((request) async {
      seen = request;
      return json(200, []);
    });

    await client.get('/coins');

    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('POST sends a JSON body', () async {
    late http.Request seen;
    final client = clientFor((request) async {
      seen = request;
      return json(201, {'id': 1});
    });

    final body = await client.post('/me/collection/items', body: {'coinId': 7});

    expect(body, {'id': 1});
    expect(seen.method, 'POST');
    expect(seen.headers['Content-Type'], contains('application/json'));
    expect(jsonDecode(seen.body), {'coinId': 7});
  });

  test('PUT and DELETE use the right methods; 204 yields null', () async {
    final methods = <String>[];
    final client = clientFor((request) async {
      methods.add(request.method);
      return http.Response('', request.method == 'DELETE' ? 204 : 200);
    });

    expect(await client.put('/x/1', body: {}), isNull);
    await client.delete('/x/1');

    expect(methods, ['PUT', 'DELETE']);
  });

  test('400 keeps the message and field errors', () async {
    final client = clientFor(
      (_) async => json(400, {
        'message': 'Validation failed',
        'fieldErrors': {'email': 'Invalid email'},
      }),
    );

    final e = await failure(client.post('/auth/register', body: {}));

    expect(e.statusCode, 400);
    expect(e.message, 'Validation failed');
    expect(e.error.fieldErrors, {'email': 'Invalid email'});
  });

  for (final status in [404, 409, 429]) {
    test('$status becomes an ApiException with the server message', () async {
      final client = clientFor(
        (_) async => json(status, {'message': 'm$status'}),
      );

      final e = await failure(client.get('/x'));

      expect(e.statusCode, status);
      expect(e.message, 'm$status');
      expect(e.isNetworkError, isFalse);
    });
  }

  test('401 notifies onUnauthorized', () async {
    var calls = 0;
    final client = clientFor(
      (_) async => json(401, {'message': 'Invalid credentials'}),
      onUnauthorized: () => calls++,
    );

    final e = await failure(client.get('/auth/me'));

    expect(e.statusCode, 401);
    expect(calls, 1);
  });

  test('500 hides server details behind a generic message', () async {
    final client = clientFor(
      (_) async => http.Response('stack trace here', 500),
    );

    final e = await failure(client.get('/x'));

    expect(e.statusCode, 500);
    expect(e.message, 'Something went wrong');
  });

  test('a non-JSON error body falls back to a generic message', () async {
    final client = clientFor((_) async => http.Response('<html>', 400));

    final e = await failure(client.get('/x'));

    expect(e.message, 'Request failed (400)');
  });

  test('connection errors become a network ApiException', () async {
    final client = clientFor((_) async => throw http.ClientException('down'));

    final e = await failure(client.get('/x'));

    expect(e.isNetworkError, isTrue);
    expect(e.message, "Can't reach the server");
  });
}
