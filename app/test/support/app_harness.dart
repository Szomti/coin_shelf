import 'dart:convert';

import 'package:coin_shelf/src/app.dart';
import 'package:coin_shelf/src/core/api/api_providers.dart';
import 'package:coin_shelf/src/core/auth/session_controller.dart';
import 'package:coin_shelf/src/core/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Coin list entry with sensible defaults.
CatalogCoin catalogCoin(
  int id, {
  String? title,
  int? owned,
  CoinType type = CoinType.standard,
}) => CatalogCoin(
  id: id,
  title: title ?? 'Coin $id',
  faceValue: 2,
  currency: 'PLN',
  coinType: type,
  minYear: 2000,
  maxYear: 2001,
  ownedQuantity: owned,
);

/// JSON of a `Page<CatalogCoin>` response.
Map<String, Object?> pageJson(
  List<CatalogCoin> items, {
  int page = 1,
  int pageSize = 24,
  int? total,
}) => Page<CatalogCoin>(
  items: items,
  page: page,
  pageSize: pageSize,
  totalItems: total ?? items.length,
).toJson((c) => c.toJson());

/// JSON of the `/coins/filters` response.
Map<String, Object?> filtersJson() => const CatalogFilters(
  types: [CoinType.standard, CoinType.collector],
  series: ['Polish Kings'],
  compositions: ['Silver'],
  faceValues: [1, 2],
  minYear: 1995,
  maxYear: 2024,
).toJson();

/// JSON of `/coins/{id}`.
Map<String, Object?> detailJson(
  int id, {
  List<CollectionItem>? myItems,
  String? series = 'Polish Kings',
}) => CoinDetail(
  Coin(
    id: id,
    title: 'Coin $id',
    faceValue: 2,
    coinType: CoinType.circulatingCommemorative,
    series: series,
    minYear: 2000,
    composition: 'Nordic gold',
    weightGrams: 8.15,
    diameterMm: 27,
    obverseDescription: 'An eagle.',
    reverseDescription: 'A king.',
    imageCredit: 'Photo: Someone',
  ),
  myItems: myItems,
).toJson();

http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

/// Fake API: records every request and answers through [handler].
class FakeApi {
  /// Creates the fake; [handler] receives each request.
  FakeApi(this.handler);

  /// Produces the response for a request.
  final Future<http.Response> Function(http.Request request) handler;

  /// Requests seen so far, oldest first.
  final List<http.Request> requests = [];

  /// Client to inject through `httpClientProvider`.
  late final MockClient client = MockClient((request) {
    requests.add(request);
    return handler(request);
  });

  /// Requests whose path is [path].
  List<http.Request> to(String path) =>
      requests.where((r) => r.url.path == path).toList();
}

/// Running app with its container and fake API.
class AppHarness {
  /// Creates the harness.
  AppHarness(this.container, this.api);

  /// Provider container of the app.
  final ProviderContainer container;

  /// Fake backend.
  final FakeApi api;

  /// Location currently shown by the router, e.g. `/?q=gold`.
  String get location {
    final configuration = container
        .read(routerProvider)
        .routerDelegate
        .currentConfiguration;
    final last = configuration.last;
    // A route opened with `push` is imperative and keeps its own location.
    return last is ImperativeRouteMatch
        ? last.matches.uri.toString()
        : configuration.uri.toString();
  }

  /// Navigates the app to [path].
  void go(String path) => container.read(routerProvider).go(path);
}

/// Pumps the whole app against [api] in a window of [width] dp.
Future<AppHarness> pumpApp(
  WidgetTester tester,
  FakeApi api, {
  bool signedIn = false,
  double width = 1000,
  double height = 800,
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      httpClientProvider.overrideWithValue(api.client),
    ],
  );
  addTearDown(container.dispose);
  if (signedIn) {
    await container
        .read(sessionProvider.notifier)
        .signIn(
          const AuthResponse(
            token: 't',
            user: User(id: 1, email: 'a@b.pl', displayName: 'Ada'),
          ),
        );
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const App()),
  );
  if (settle) await tester.pumpAndSettle();
  return AppHarness(container, api);
}

/// JSON of a successful register or login response.
Map<String, Object?> authJson({String name = 'Ada', String email = 'a@b.pl'}) =>
    AuthResponse(
      token: 'jwt',
      user: User(id: 1, email: email, displayName: name),
    ).toJson();

/// API that answers `/auth/*` through [auth] and everything else with an empty
/// catalogue.
FakeApi authApi(Future<http.Response> Function(http.Request request) auth) {
  final catalog = catalogApi([]);
  return FakeApi(
    (request) => request.url.path.startsWith('/auth')
        ? auth(request)
        : catalog.handler(request),
  );
}

/// API that serves [coins] for the list, plus filters and details.
FakeApi catalogApi(
  List<CatalogCoin> coins, {
  int? total,
  Map<String, Object?> Function(int id)? detail,
}) => FakeApi((request) async {
  final path = request.url.path;
  if (path == '/coins/filters') return jsonResponse(filtersJson());
  if (path == '/coins') {
    final page = int.parse(request.url.queryParameters['page'] ?? '1');
    return jsonResponse(pageJson(coins, page: page, total: total));
  }
  final match = RegExp(r'^/coins/(\d+)$').firstMatch(path);
  if (match != null) {
    final id = int.parse(match.group(1)!);
    if (detail == null) {
      return jsonResponse({'message': 'Coin not found'}, 404);
    }
    return jsonResponse(detail(id));
  }
  return jsonResponse({'message': 'Not found'}, 404);
});
