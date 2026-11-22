import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Thrown when the Numista API returns an error response.
class NumistaException implements Exception {
  /// Creates an exception for a failed request.
  NumistaException(this.statusCode, this.message);

  /// HTTP status code returned by Numista.
  final int statusCode;

  /// Response body or a short description.
  final String message;

  /// Whether the monthly quota / rate limit was hit (HTTP 429).
  bool get isQuotaExceeded => statusCode == 429;

  @override
  String toString() => 'NumistaException($statusCode): $message';
}

/// Minimal client for the Numista catalogue API v3
/// (https://en.numista.com/api/doc/).
///
/// Successful responses are cached as JSON files in [cacheDir], so re-running
/// an import does not use up the (limited) monthly request quota and can be
/// resumed after hitting it.
class NumistaClient {
  /// Creates a client authenticated with the given Numista API key.
  NumistaClient({
    required this._apiKey,
    http.Client? httpClient,
    this.cacheDir,
    this.requestDelay = const Duration(milliseconds: 300),
    this.lang = 'en',
  }) : _http = httpClient ?? http.Client();

  static final _baseUri = Uri.parse('https://api.numista.com/v3/');

  /// Object type id of coins in Numista (`GET /object_types`).
  static const coinObjectType = 147;

  final String _apiKey;
  final http.Client _http;

  /// Directory for cached responses, `null` disables caching.
  final Directory? cacheDir;

  /// Pause before every network request, to be polite to the API.
  final Duration requestDelay;

  /// Language of titles and descriptions (`en`, `es` or `fr`).
  final String lang;

  /// Number of requests that actually hit the network (cache misses).
  int networkRequests = 0;

  /// Returns all issuers (countries / periods) known to Numista.
  Future<List<Map<String, Object?>>> issuers() async {
    final json = await _get('issuers') as Map<String, Object?>;
    return (json['issuers'] as List).cast<Map<String, Object?>>();
  }

  /// Searches coin types, following all result pages.
  ///
  /// [date] is a Gregorian year or range, e.g. `1995-2014`.
  Stream<Map<String, Object?>> searchCoinTypes({
    required String issuer,
    String? query,
    String? date,
  }) async* {
    const pageSize = 100;
    for (var page = 1; ; page++) {
      final json = await _get('types', {
        'issuer': issuer,
        'object_type': '$coinObjectType',
        'q': ?query,
        'date': ?date,
        'page': '$page',
        'count': '$pageSize',
      }) as Map<String, Object?>;
      final types = (json['types'] as List).cast<Map<String, Object?>>();
      yield* Stream.fromIterable(types);
      final total = json['count'] as int;
      if (types.isEmpty || page * pageSize >= total) return;
    }
  }

  /// Returns full details of a coin type (value, composition, pictures...).
  Future<Map<String, Object?>> type(int id) async =>
      await _get('types/$id') as Map<String, Object?>;

  /// Closes the underlying HTTP client.
  void close() => _http.close();

  Future<Object?> _get(
    String path, [
    Map<String, String> query = const {},
  ]) async {
    final uri = _baseUri
        .resolve(path)
        .replace(queryParameters: {...query, 'lang': lang});

    final cacheFile = _cacheFileFor(uri);
    if (cacheFile != null && cacheFile.existsSync()) {
      return jsonDecode(await cacheFile.readAsString());
    }

    await Future<void>.delayed(requestDelay);
    networkRequests++;
    final response = await _http.get(
      uri,
      headers: {'Numista-API-Key': _apiKey},
    );
    if (response.statusCode != 200) {
      throw NumistaException(response.statusCode, response.body);
    }

    final body = utf8.decode(response.bodyBytes);
    if (cacheFile != null) {
      await cacheFile.parent.create(recursive: true);
      await cacheFile.writeAsString(body);
    }
    return jsonDecode(body);
  }

  File? _cacheFileFor(Uri uri) {
    final dir = cacheDir;
    if (dir == null) return null;
    // Path + query without the API key, made filesystem-safe.
    final name = '${uri.path}?${uri.query}'.replaceAll(
      RegExp(r'[^A-Za-z0-9._-]+'),
      '_',
    );
    return File('${dir.path}${Platform.pathSeparator}$name.json');
  }
}
