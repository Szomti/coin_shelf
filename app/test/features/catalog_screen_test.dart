import 'dart:async';

import 'package:coin_shelf/src/core/ui/coin_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  group('Loading feedback', () {
    testWidgets('keeps the results on screen while the next query loads', (
      tester,
    ) async {
      final pending = Completer<http.Response>();
      final api = FakeApi((request) async {
        final path = request.url.path;
        if (path == '/coins/filters') return jsonResponse(filtersJson());
        if (path == '/coins') {
          if (request.url.queryParameters['q'] == null) {
            return jsonResponse(pageJson([catalogCoin(1, title: 'Alpha')]));
          }
          return pending.future;
        }
        return jsonResponse({'message': 'Not found'}, 404);
      });
      final app = await pumpApp(tester, api);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      app.go('/?q=beta');
      await tester.pump();
      await tester.pump();
      // The old card and count stay; a progress bar says more is coming.
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('1 coin'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      pending.complete(jsonResponse(pageJson([catalogCoin(2, title: 'Beta')])));
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('filters that fail to load can be retried from the sheet', (
      tester,
    ) async {
      var fail = true;
      final api = FakeApi((request) async {
        final path = request.url.path;
        if (path == '/coins/filters') {
          return fail
              ? jsonResponse({'message': 'Server down'}, 500)
              : jsonResponse(filtersJson());
        }
        if (path == '/coins') return jsonResponse(pageJson([catalogCoin(1)]));
        return jsonResponse({'message': 'Not found'}, 404);
      });
      await pumpApp(tester, api, width: 400);

      final button = find.widgetWithText(FilledButton, 'Filters');
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      // The open sheet follows the reload and now shows the filters.
      expect(find.widgetWithText(FilterChip, 'Collector'), findsOneWidget);
    });
  });

  group('Catalog', () {
    testWidgets('shows a card per coin and the result count', (tester) async {
      final api = catalogApi([
        catalogCoin(1, title: 'Alpha'),
        catalogCoin(2, title: 'Beta'),
      ]);
      await pumpApp(tester, api);

      expect(find.byType(CoinCard), findsNWidgets(2));
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('2 coins'), findsOneWidget);
      expect(api.to('/coins').single.url.queryParameters, {
        'sort': 'title',
        'order': 'asc',
        'page': '1',
        'pageSize': '24',
      });
    });

    testWidgets('reads search, filters, sort and page from the URL', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)], total: 100);
      final app = await pumpApp(tester, api);

      app.go(
        '/?q=gold&type=collector&minYear=1999&sort=year&order=desc&page=2',
      );
      await tester.pumpAndSettle();

      final params = api.to('/coins').last.url.queryParameters;
      expect(params['q'], 'gold');
      expect(params['type'], 'collector');
      expect(params['minYear'], '1999');
      expect(params['sort'], 'year');
      expect(params['order'], 'desc');
      expect(params['page'], '2');
      // The search box shows the text from the URL.
      expect(find.widgetWithText(SearchBar, 'gold'), findsOneWidget);
    });

    testWidgets('invalid URL parameters fall back to defaults', (tester) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api);

      app.go('/?page=abc&sort=nonsense');
      await tester.pumpAndSettle();

      final params = api.to('/coins').last.url.queryParameters;
      expect(params['page'], '1');
      expect(params['sort'], 'title');
      expect(find.byType(CoinCard), findsOneWidget);
    });

    testWidgets('typing in the search box updates the URL after a pause', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api);

      await tester.enterText(find.byType(SearchBar), 'silver');
      await tester.pump(const Duration(milliseconds: 100));
      expect(app.location, '/', reason: 'still debouncing');

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(app.location, '/?q=silver');
      expect(api.to('/coins').last.url.queryParameters['q'], 'silver');
    });

    testWidgets('choosing a sort option updates the URL', (tester) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api);

      await tester.tap(find.text('Title A–Z'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year, newest first'));
      await tester.pumpAndSettle();

      expect(app.location, '/?sort=year&order=desc');
      expect(find.text('Year, newest first'), findsOneWidget);
    });

    testWidgets('filter panel is visible on a wide window and filters work', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api, width: 1000);

      expect(find.text('Filters'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'Collector'));
      await tester.pumpAndSettle();

      expect(app.location, '/?type=collector');
      expect(api.to('/coins').last.url.queryParameters['type'], 'collector');
    });

    testWidgets('changing a filter resets the page to 1', (tester) async {
      final api = catalogApi([catalogCoin(1)], total: 100);
      final app = await pumpApp(tester, api);
      app.go('/?page=3');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Collector'));
      await tester.pumpAndSettle();

      expect(app.location, '/?type=collector');
    });

    testWidgets('year range is applied on submit and validated', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api);

      await tester.enterText(find.widgetWithText(TextField, 'From'), '2010');
      // Moving to the next field applies the value typed so far.
      await tester.enterText(find.widgetWithText(TextField, 'To'), '2005');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      // The message is the error of the "To" field, not a loose text.
      expect(
        find.descendant(
          of: find.widgetWithText(TextField, 'To'),
          matching: find.text('"From" must not be after "To"'),
        ),
        findsOneWidget,
      );
      expect(app.location, '/?minYear=2010');

      await tester.enterText(find.widgetWithText(TextField, 'To'), '2015');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(app.location, '/?minYear=2010&maxYear=2015');
    });

    testWidgets('compact window opens filters in a bottom sheet with chips', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api, width: 400);
      expect(find.widgetWithText(FilterChip, 'Collector'), findsNothing);

      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Collector'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(app.location, '/?type=collector');
      // The active filter is shown as a removable chip and counted.
      expect(find.widgetWithText(InputChip, 'Collector'), findsOneWidget);
      expect(find.text('Filters (1)'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(InputChip, 'Collector'),
          matching: find.byIcon(Icons.clear),
        ),
      );
      await tester.pumpAndSettle();
      expect(app.location, '/');
    });

    testWidgets('medium window opens filters in a side sheet', (tester) async {
      final api = catalogApi([catalogCoin(1)]);
      await pumpApp(tester, api, width: 700);

      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, 'Collector'), findsOneWidget);
      // "Clear all" sits at the trailing edge of the sheet; the sheet is at
      // most 400dp wide and ends at the window edge.
      final clear = tester.getRect(find.text('Clear all'));
      expect(clear.left, greaterThanOrEqualTo(700 - 400));
      expect(clear.right, lessThanOrEqualTo(700));
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('shows a skeleton while loading', (tester) async {
      final api = FakeApi((request) async {
        if (request.url.path == '/coins/filters') {
          return jsonResponse(filtersJson());
        }
        await Future<void>.delayed(const Duration(seconds: 1));
        return jsonResponse(pageJson([catalogCoin(1)]));
      });
      final app = await pumpApp(tester, api, settle: false);
      await tester.pump();
      expect(find.byType(CoinCard), findsNothing);
      expect(find.byType(Card), findsWidgets);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(CoinCard), findsOneWidget);
      expect(app.api.to('/coins'), hasLength(1));
    });

    testWidgets('empty result offers to clear the filters', (tester) async {
      final api = catalogApi([]);
      final app = await pumpApp(tester, api);
      app.go('/?q=zzz&type=collector');
      await tester.pumpAndSettle();

      expect(find.text('No coins match your filters'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();

      expect(app.location, '/');
    });

    testWidgets('error shows a message and Retry loads again', (tester) async {
      var fail = true;
      final api = FakeApi((request) async {
        if (request.url.path == '/coins/filters') {
          return jsonResponse(filtersJson());
        }
        if (fail) return jsonResponse({'message': 'boom'}, 500);
        return jsonResponse(pageJson([catalogCoin(1, title: 'Alpha')]));
      });
      await pumpApp(tester, api);

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('boom'), findsNothing);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
    });

    testWidgets('paginator opens the chosen page and resets scroll', (
      tester,
    ) async {
      final api = catalogApi([
        for (var i = 1; i <= 24; i++) catalogCoin(i),
      ], total: 100);
      final app = await pumpApp(tester, api);

      // The paginator is built lazily, so scroll to the end of the results.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(app.location, '/?page=2');
      expect(api.to('/coins').last.url.queryParameters['page'], '2');
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).last,
      );
      expect(scrollable.position.pixels, 0);
    });

    testWidgets('page past the end offers the first page', (tester) async {
      final api = catalogApi([], total: 5);
      final app = await pumpApp(tester, api);
      app.go('/?page=9');
      await tester.pumpAndSettle();

      expect(find.text('This page is empty'), findsOneWidget);
      await tester.tap(find.text('Go to first page'));
      await tester.pumpAndSettle();
      expect(app.location, '/');
    });

    testWidgets('owned badge only for signed-in users with owned coins', (
      tester,
    ) async {
      final api = catalogApi([
        catalogCoin(1, owned: 2),
        catalogCoin(2, owned: 0),
      ]);
      await pumpApp(tester, api, signedIn: true);

      expect(find.text('Owned ×2'), findsOneWidget);
      expect(find.textContaining('Owned ×0'), findsNothing);
      expect(api.to('/coins').first.headers['Authorization'], 'Bearer t');
    });

    testWidgets('cards do not overflow at 200% text scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final api = catalogApi([
        for (var i = 1; i <= 6; i++)
          catalogCoin(i, title: 'A rather long coin title number $i'),
      ]);
      await pumpApp(tester, api, width: 500);

      expect(tester.takeException(), isNull);
      expect(find.byType(CoinCard), findsWidgets);
    });

    testWidgets('layout is stable at every breakpoint', (tester) async {
      final api = catalogApi([for (var i = 1; i <= 30; i++) catalogCoin(i)]);
      for (final width in [
        360.0,
        599.0,
        600.0,
        839.0,
        840.0,
        1199.0,
        1200.0,
        1700.0,
      ]) {
        await pumpApp(tester, api, width: width);
        expect(tester.takeException(), isNull, reason: 'width $width');
        expect(find.byType(CoinCard), findsWidgets, reason: 'width $width');
      }
    });
  });
}
