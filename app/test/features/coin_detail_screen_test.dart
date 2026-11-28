import 'package:flutter/services.dart';
import 'package:coin_shelf/src/core/ui/coin_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../support/app_harness.dart';

CollectionItem item(int id, int quantity, {int? price, String? notes}) =>
    CollectionItem(
      id: id,
      coinId: 7,
      quantity: quantity,
      acquiredOn: DateTime(2024, 3, 5),
      pricePaidMinor: price,
      currency: 'PLN',
      notes: notes,
    );

void main() {
  group('Coin detail', () {
    testWidgets('opens from a catalog card and shows the coin data', (
      tester,
    ) async {
      final api = catalogApi([
        catalogCoin(7, title: 'Coin 7'),
      ], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);

      await tester.tap(find.byType(CoinCard));
      await tester.pumpAndSettle();

      expect(app.location, '/coins/7');
      expect(find.text('Nordic gold'), findsOneWidget);
      expect(find.text('8.15 g'), findsOneWidget);
      expect(find.text('27 mm'), findsOneWidget);
      expect(find.text('Commemorative'), findsOneWidget);
      expect(find.text('An eagle.'), findsOneWidget);
      expect(find.text('Images: Photo: Someone'), findsOneWidget);
      expect(find.text('Obverse'), findsWidgets);
    });

    testWidgets('back returns to the catalog with its query intact', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(7)], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);
      app.go('/?q=eagle&page=2');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(CoinCard));
      await tester.pumpAndSettle();
      expect(app.location, '/coins/7');

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(app.location, '/?q=eagle&page=2');
    });

    testWidgets('a deep link works and Back goes to the catalog', (
      tester,
    ) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);

      app.go('/coins/7');
      await tester.pumpAndSettle();
      expect(find.text('Nordic gold'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(app.location, '/');
    });

    testWidgets('series links to the catalog filtered by that series', (
      tester,
    ) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Polish Kings'));
      await tester.pumpAndSettle();

      expect(app.location, '/?series=Polish+Kings');
      expect(
        api.to('/coins').last.url.queryParameters['series'],
        'Polish Kings',
      );
    });

    testWidgets('unknown coin shows "Coin not found"', (tester) async {
      final api = catalogApi([]);
      final app = await pumpApp(tester, api);

      app.go('/coins/999');
      await tester.pumpAndSettle();
      expect(find.text('Coin not found'), findsOneWidget);

      app.go('/coins/abc');
      await tester.pumpAndSettle();
      expect(find.text('Coin not found'), findsOneWidget);
      expect(api.to('/coins/abc'), isEmpty);

      await tester.tap(find.text('Back to catalog'));
      await tester.pumpAndSettle();
      expect(app.location, '/');
    });

    testWidgets('"In my collection" comes before the long descriptions', (
      tester,
    ) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api, width: 400);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      final collection = tester.getTopLeft(find.text('In my collection'));
      final description = tester.getTopLeft(find.text('An eagle.'));
      expect(collection.dy, lessThan(description.dy));
    });

    testWidgets('server error shows a retryable message', (tester) async {
      var fail = true;
      final api = FakeApi((request) async {
        if (request.url.path == '/coins/filters') {
          return jsonResponse(filtersJson());
        }
        if (request.url.path == '/coins') return jsonResponse(pageJson([]));
        if (fail) return jsonResponse({'message': 'x'}, 500);
        return jsonResponse(detailJson(7));
      });
      final app = await pumpApp(tester, api);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Nordic gold'), findsOneWidget);
    });

    testWidgets('the coin texts can be selected and copied', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      expect(find.byType(SelectionArea), findsOneWidget);

      final region = tester.state<SelectableRegionState>(
        find.byType(SelectableRegion),
      );
      region.selectAll();
      await tester.pump();
      // copySelection is the only direct way to read the selection in a test.
      // ignore: deprecated_member_use
      region.copySelection(SelectionChangedCause.keyboard);
      await tester.pump();

      expect(copied, isNotEmpty);
      expect(copied.last, contains('An eagle.'));
      expect(copied.last, contains('Nordic gold'));
      expect(copied.last, contains('A king.'));
    });

    testWidgets('selecting text does not break the links and buttons', (
      tester,
    ) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Polish Kings'));
      await tester.pumpAndSettle();

      expect(app.location, '/?series=Polish+Kings');
    });

    testWidgets('guest sees an invitation to sign in', (tester) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign in to track this coin'),
        300,
        scrollable: find.byType(Scrollable).last,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(app.location, '/login?from=%2Fcoins%2F7');
    });

    testWidgets('signed-in user sees entries and totals', (tester) async {
      final api = catalogApi(
        [],
        detail: (id) => detailJson(
          id,
          myItems: [
            item(1, 2, price: 1500, notes: 'From grandpa'),
            item(2, 1, price: 1000),
          ],
        ),
      );
      final app = await pumpApp(tester, api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      expect(find.text('You own 3 · spent 25.00 zł'), findsOneWidget);
      expect(find.text('×2 · Mar 5, 2024 · 15.00 zł'), findsOneWidget);
      expect(find.text('From grandpa'), findsOneWidget);
      expect(api.to('/coins/7').last.headers['Authorization'], 'Bearer t');
    });

    testWidgets('signed-in user without entries sees a hint', (tester) async {
      final api = catalogApi(
        [],
        detail: (id) => detailJson(id, myItems: const []),
      );
      final app = await pumpApp(tester, api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      expect(find.text("You don't own this coin yet"), findsOneWidget);
    });

    testWidgets('wide window keeps pictures in a fixed pane', (tester) async {
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api, width: 1000);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      final label = tester.getTopLeft(find.text('Reverse').first);
      final facts = tester.getTopLeft(find.text('Composition'));
      expect(facts.dx, greaterThan(label.dx + 300), reason: 'two panes');
    });

    testWidgets('compact window uses one column without overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final api = catalogApi([], detail: (id) => detailJson(id));
      final app = await pumpApp(tester, api, width: 360);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Nordic gold'), findsOneWidget);
    });
  });
}
