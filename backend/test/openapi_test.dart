import 'dart:convert';
import 'dart:io';

import 'package:backend/src/app.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'fakes.dart';

/// Every route of the API, as `METHOD /path` with OpenAPI `{param}` syntax.
///
/// Update together with the controllers and `openapi.yaml`.
const _routes = {
  'POST /auth/register',
  'POST /auth/login',
  'GET /auth/me',
  'GET /coins',
  'GET /coins/filters',
  'GET /coins/{id}',
  'GET /me/collection',
  'GET /me/collection/stats',
  'GET /me/collection/items',
  'POST /me/collection/items',
  'PUT /me/collection/items/{id}',
  'DELETE /me/collection/items/{id}',
  'GET /me/series',
  'GET /me/series/coins',
};

const _methods = {'get', 'post', 'put', 'delete', 'patch'};

/// Schema name → parse-and-serialize through the shared DTO.
final Map<String, Object? Function(Map<String, Object?>)> _roundTrips = {
  'ApiError': (j) => ApiError.fromJson(j).toJson(),
  'User': (j) => User.fromJson(j).toJson(),
  'AuthResponse': (j) => AuthResponse.fromJson(j).toJson(),
  'RegisterRequest': (j) => RegisterRequest.fromJson(j).toJson(),
  'LoginRequest': (j) => LoginRequest.fromJson(j).toJson(),
  'CatalogCoin': (j) => CatalogCoin.fromJson(j).toJson(),
  'CatalogCoinPage': (j) =>
      Page.fromJson(j, CatalogCoin.fromJson).toJson((c) => c.toJson()),
  'CatalogFilters': (j) => CatalogFilters.fromJson(j).toJson(),
  'CoinDetail': (j) => CoinDetail.fromJson(j).toJson(),
  'CollectionItem': (j) => CollectionItem.fromJson(j).toJson(),
  'CollectionItemRequest': (j) => CollectionItemRequest.fromJson(j).toJson(),
  'CollectionEntryPage': (j) =>
      Page.fromJson(j, CollectionEntry.fromJson).toJson((e) => e.toJson()),
  'CollectionStats': (j) => CollectionStats.fromJson(j).toJson(),
  'SeriesProgress': (j) => SeriesProgress.fromJson(j).toJson(),
};

void main() {
  final text = File('openapi.yaml').readAsStringSync();
  // Plain maps and lists instead of YamlMap / YamlList.
  final spec = jsonDecode(jsonEncode(loadYaml(text))) as Map<String, Object?>;
  final paths = spec['paths'] as Map<String, Object?>;

  /// (`METHOD /path`, operation) for every operation of the document.
  final operations = <String, Map<String, Object?>>{
    for (final MapEntry(key: path, value: item) in paths.entries)
      for (final MapEntry(key: method, value: op)
          in (item as Map<String, Object?>).entries)
        if (_methods.contains(method))
          '${method.toUpperCase()} $path': op as Map<String, Object?>,
  };

  test('is OpenAPI 3.1 with info and servers', () {
    expect(spec['openapi'], startsWith('3.1.'));
    expect((spec['info'] as Map)['title'], isNotEmpty);
    expect(spec['servers'], isNotEmpty);
  });

  test('documents exactly the routes of the server', () {
    expect(operations.keys.toSet(), _routes);
  });

  test('every operation has an id, a summary, a tag and responses', () {
    final ids = <String>{};
    final tags = {
      for (final t in spec['tags'] as List) (t as Map)['name'] as String,
    };
    for (final MapEntry(key: route, value: op) in operations.entries) {
      expect(op['operationId'], isA<String>(), reason: route);
      expect(ids.add(op['operationId'] as String), isTrue, reason: route);
      expect(op['summary'], isA<String>(), reason: route);
      expect(tags, containsAll(op['tags'] as List), reason: route);
      expect(op['responses'] as Map, isNotEmpty, reason: route);
    }
  });

  test('routes that need a token declare bearerAuth and 401', () {
    for (final MapEntry(key: route, value: op) in operations.entries) {
      if (!route.contains(' /me/') && route != 'GET /auth/me') continue;
      expect(op['security'], [
        {'bearerAuth': <Object?>[]},
      ], reason: route);
      expect((op['responses'] as Map).keys, contains('401'), reason: route);
    }
  });

  test('every \$ref points to an existing component', () {
    final refs = <String>[];
    void walk(Object? node) {
      if (node is Map) {
        final ref = node[r'$ref'];
        if (ref is String) refs.add(ref);
        node.values.forEach(walk);
      } else if (node is List) {
        node.forEach(walk);
      }
    }

    walk(spec);
    expect(refs, isNotEmpty);
    for (final ref in refs) {
      expect(ref, startsWith('#/'), reason: ref);
      Object? target = spec;
      for (final part in ref.substring(2).split('/')) {
        target = (target as Map?)?[part];
      }
      expect(target, isNotNull, reason: 'Unresolved $ref');
    }
  });

  group('examples match the shared DTOs exactly', () {
    /// Checks [example] against the schema [schema] (a `$ref` or an array of
    /// `$ref`s) by parsing it with the DTO and serializing it back.
    void check(String where, Map<String, Object?> media) {
      final example = media['example'];
      final schema = media['schema'] as Map<String, Object?>?;
      if (example == null || schema == null) return;
      final isArray = schema['type'] == 'array';
      final ref =
          (isArray ? (schema['items'] as Map)[r'$ref'] : schema[r'$ref'])
              as String;
      final name = ref.split('/').last;
      final roundTrip = _roundTrips[name];
      expect(roundTrip, isNotNull, reason: '$where: no DTO for $name');
      final items = isArray ? example as List : [example];
      for (final item in items) {
        expect(
          roundTrip!((item as Map).cast()),
          item,
          reason: '$where ($name)',
        );
      }
    }

    Map<String, Object?> resolve(Map<String, Object?> node) {
      final ref = node[r'$ref'];
      if (ref is! String) return node;
      Object? target = spec;
      for (final part in ref.substring(2).split('/')) {
        target = (target as Map)[part];
      }
      return target as Map<String, Object?>;
    }

    Map<String, Object?>? json(Map<String, Object?> holder) =>
        (holder['content'] as Map?)?['application/json']
            as Map<String, Object?>?;

    for (final MapEntry(key: route, value: op) in operations.entries) {
      test(route, () {
        final body = op['requestBody'] as Map<String, Object?>?;
        if (body != null) check('$route request', json(body)!);
        for (final MapEntry(key: code, value: response)
            in (op['responses'] as Map<String, Object?>).entries) {
          final media = json(resolve(response as Map<String, Object?>));
          if (media != null) check('$route $code', media);
        }
      });
    }

    test('shared error responses', () {
      final responses =
          (spec['components'] as Map)['responses'] as Map<String, Object?>;
      for (final MapEntry(key: name, value: response) in responses.entries) {
        final media = json(response as Map<String, Object?>);
        if (media != null) check(name, media);
      }
    });
  });

  group('served by the backend', () {
    late Handler handler;

    setUp(() {
      final deps = testDeps(CoinService(CountingRepository()));
      handler = buildHandler(
        AppDependencies(
          coinService: deps.coinService,
          authService: deps.authService,
          collectionService: deps.collectionService,
          seriesService: deps.seriesService,
          tokenService: deps.tokenService,
          openApiSpec: text,
        ),
        log: (_) {},
      );
    });

    Future<Response> send(
      String method,
      String path, {
      Map<String, String>? headers,
      String? body,
    }) => Future.sync(
      () => handler(
        Request(
          method,
          Uri.parse('http://localhost$path'),
          headers: headers,
          body: body,
        ),
      ),
    );

    test('GET /openapi.yaml returns the document', () async {
      final response = await send('GET', '/openapi.yaml');
      expect(response.statusCode, 200);
      expect(response.headers['content-type'], startsWith('application/yaml'));
      expect(await response.readAsString(), text);
    });

    test('GET /docs returns the Swagger UI page', () async {
      final response = await send('GET', '/docs');
      expect(response.statusCode, 200);
      expect(response.headers['content-type'], startsWith('text/html'));
      final html = await response.readAsString();
      expect(html, contains('SwaggerUIBundle'));
      expect(html, contains("url: '/openapi.yaml'"));
    });

    test('docs routes are absent without a spec', () async {
      final bare = buildHandler(
        testDeps(CoinService(CountingRepository())),
        log: (_) {},
      );
      final response = await bare(
        Request('GET', Uri.parse('http://localhost/docs')),
      );
      expect(response.statusCode, 404);
    });

    test('every documented operation reaches a route', () async {
      final token = testTokens().issue(1);
      for (final route in operations.keys) {
        final [method, path] = route.split(' ');
        final response = await send(
          method,
          path.replaceAll(RegExp(r'\{\w+\}'), '1'),
          headers: {
            'authorization': 'Bearer $token',
            'content-type': 'application/json',
          },
          body: method == 'GET' || method == 'DELETE' ? null : '{}',
        );
        final body = await response.readAsString();
        expect(body, isNot(contains('Route not found')), reason: route);
        expect(
          (operations[route]!['responses'] as Map).keys,
          contains('${response.statusCode}'),
          reason: '$route answered ${response.statusCode}, not documented',
        );
      }
    });
  });
}
