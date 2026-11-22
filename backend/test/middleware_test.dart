import 'dart:convert';

import 'package:backend/src/core/http/api_exception.dart';
import 'package:backend/src/core/http/json.dart';
import 'package:backend/src/core/http/middleware.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  Request request() => Request('GET', Uri.parse('http://localhost/x'));

  group('errorHandler', () {
    test('maps ApiException to its status and ApiError body', () async {
      final handler = errorHandler(log: (_) {})((_) {
        throw const ConflictException('Email already taken');
      });
      final response = await handler(request());
      expect(response.statusCode, 409);
      expect(jsonDecode(await response.readAsString()), {
        'message': 'Email already taken',
      });
    });

    test('keeps field errors of ValidationException', () async {
      final handler = errorHandler(log: (_) {})((_) {
        throw const ValidationException({'email': 'Invalid'});
      });
      final response = await handler(request());
      expect(response.statusCode, 400);
      expect(
        (jsonDecode(await response.readAsString()) as Map)['fieldErrors'],
        {'email': 'Invalid'},
      );
    });

    test('hides details of unexpected errors behind a 500', () async {
      final logged = <String>[];
      final handler = errorHandler(log: logged.add)((_) {
        throw StateError('secret db password');
      });
      final response = await handler(request());
      expect(response.statusCode, 500);
      final body = await response.readAsString();
      expect(body, isNot(contains('secret')));
      expect(jsonDecode(body), {'message': 'Internal server error'});
      expect(logged.single, contains('secret db password'));
    });
  });

  group('readJson', () {
    Request post(String body) =>
        Request('POST', Uri.parse('http://localhost/x'), body: body);

    test('parses an object', () async {
      expect(await readJson(post('{"a":1}')), {'a': 1});
    });

    test('throws 400 for invalid JSON and non-objects', () async {
      for (final body in ['', '{bad', '[1]', '"x"']) {
        await expectLater(
          readJson(post(body)),
          throwsA(isA<ValidationException>()),
          reason: body,
        );
      }
    });
  });

  group('cors', () {
    test('adds no headers when no origin is configured', () async {
      final response = await cors(null)((_) => Response.ok('ok'))(request());
      expect(response.headers, isNot(contains('access-control-allow-origin')));
    });
  });
}
