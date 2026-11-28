import 'package:coin_shelf/src/core/ui/coin_card.dart';
import 'package:coin_shelf/src/features/series/ui/series_url_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../support/app_harness.dart';
import '../support/fake_backend.dart';

/// Kings: 4 coins, 1 owned. Queens: 2 coins, both owned (complete).
/// Dukes: 3 coins, none owned.
FakeBackend seriesBackend() => FakeBackend(
  coins: [
    for (var i = 1; i <= 4; i++)
      FakeBackend.coin(i, 'King $i', series: 'Kings'),
    for (var i = 11; i <= 12; i++)
      FakeBackend.coin(i, 'Queen $i', series: 'Queens'),
    for (var i = 21; i <= 23; i++)
      FakeBackend.coin(i, 'Duke $i', series: 'Dukes'),
  ],
  items: [
    FakeBackend.item(1, 1, 1),
    FakeBackend.item(2, 11, 1),
    FakeBackend.item(3, 12, 2),
  ],
);

Future<AppHarness> openSeries(
  WidgetTester tester,
  FakeBackend backend, {
  String path = '/series',
  double width = 1000,
  double height = 800,
}) async {
  final app = await pumpApp(
    tester,
    backend.api,
    signedIn: true,
    width: width,
    height: height,
  );
  app.go(path);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  group('SeriesUrlState', () {
    test('omits defaults from the location', () {
      expect(const SeriesUrlState().location, '/series');
      expect(
        const SeriesUrlState(q: 'k', scope: SeriesScope.all).location,
        '/series?q=k&scope=all',
      );
      expect(
        const SeriesUrlState(name: 'Polish Kings').location,
        '/series/detail?name=Polish+Kings',
      );
      expect(
        const SeriesUrlState(
          name: 'A',
          status: SeriesCoinStatus.owned,
          page: 3,
          sort: SeriesSort.name,
        ).location,
        '/series/detail?sort=name&name=A&status=owned&page=3',
      );
    });

    test('parses leniently and round-trips', () {
      expect(
        SeriesUrlState.fromParameters({
          'sort': 'zzz',
          'scope': '?',
          'status': 'x',
          'page': '-4',
        }),
        const SeriesUrlState(),
      );
      const state = SeriesUrlState(
        q: 'a&b',
        sort: SeriesSort.name,
        scope: SeriesScope.all,
        name: 'Kings/Queens',
        status: SeriesCoinStatus.all,
        page: 2,
      );
      expect(
        SeriesUrlState.fromParameters(
          Uri.parse(state.location).queryParameters,
        ),
        state,
      );
    });

    test('opening a series resets its view, list state is kept', () {
      const state = SeriesUrlState(
        q: 'k',
        scope: SeriesScope.all,
        name: 'A',
        status: SeriesCoinStatus.owned,
        page: 4,
      );
      final other = state.withName('B');
      expect(other.q, 'k');
      expect(other.scope, SeriesScope.all);
      expect(other.status, SeriesCoinStatus.missing);
      expect(other.page, 1);
      expect(state.withStatus(SeriesCoinStatus.all).page, 1);
      expect(state.withName(null).location, '/series?q=k&scope=all');
    });
  });

  group('Series list', () {
    testWidgets('shows progress of the series the user collects', (
      tester,
    ) async {
      final backend = seriesBackend();
      await openSeries(tester, backend);

      expect(find.text('Kings'), findsOneWidget);
      expect(find.text('1 / 4 · 25%'), findsOneWidget);
      expect(find.text('Queens'), findsOneWidget);
      expect(find.text('2 / 2 · 100%'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      // Not collected yet, so hidden in the default scope.
      expect(find.text('Dukes'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    });

    testWidgets('lists the most complete series first, then by name', (
      tester,
    ) async {
      await openSeries(tester, seriesBackend());

      final queens = tester.getTopLeft(find.text('Queens')).dy;
      final kings = tester.getTopLeft(find.text('Kings')).dy;
      expect(queens, lessThan(kings));
    });

    testWidgets('"All series" also lists series without owned coins', (
      tester,
    ) async {
      final backend = seriesBackend();
      final app = await openSeries(tester, backend);

      await tester.tap(find.text('All series'));
      await tester.pumpAndSettle();

      expect(app.location, '/series?scope=all');
      expect(find.text('Dukes'), findsOneWidget);
      expect(find.text('0 / 3 · 0%'), findsOneWidget);
      expect(
        backend.api.to('/me/series').last.url.queryParameters['scope'],
        'all',
      );
    });

    testWidgets('search filters by name after a pause', (tester) async {
      final backend = seriesBackend();
      final app = await openSeries(tester, backend);

      await tester.enterText(find.byType(SearchBar), 'king');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(app.location, '/series?q=king');
      expect(find.text('Kings'), findsOneWidget);
      expect(find.text('Queens'), findsNothing);
    });

    testWidgets('a search without results offers to clear it', (tester) async {
      final app = await openSeries(tester, seriesBackend());

      app.go('/series?q=zzz');
      await tester.pumpAndSettle();
      expect(find.text('No series match your search'), findsOneWidget);

      await tester.tap(find.text('Clear search'));
      await tester.pumpAndSettle();
      expect(app.location, '/series');
      expect(find.text('Kings'), findsOneWidget);
    });

    testWidgets('sort menu switches to alphabetical order', (tester) async {
      final app = await openSeries(tester, seriesBackend());

      await tester.tap(find.text('Most complete first'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name A–Z'));
      await tester.pumpAndSettle();

      expect(app.location, '/series?sort=name');
      final kings = tester.getTopLeft(find.text('Kings')).dy;
      final queens = tester.getTopLeft(find.text('Queens')).dy;
      expect(kings, lessThan(queens));
    });

    testWidgets('an empty "mine" list offers all series', (tester) async {
      final backend = FakeBackend(
        coins: [FakeBackend.coin(1, 'King 1', series: 'Kings')],
      );
      final app = await openSeries(tester, backend);

      expect(find.text("You don't collect any series yet"), findsOneWidget);
      await tester.tap(find.text('Show all series'));
      await tester.pumpAndSettle();

      expect(app.location, '/series?scope=all');
      expect(find.text('Kings'), findsOneWidget);
    });

    testWidgets('a failing request shows an error with Retry', (tester) async {
      final backend = seriesBackend();
      var fail = true;
      final api = FakeApi((request) async {
        if (request.url.path == '/me/series' && fail) {
          return jsonResponse({'message': 'x'}, 500);
        }
        return backend.api.handler(request);
      });
      final app = await pumpApp(tester, api, signedIn: true);
      app.go('/series');
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Kings'), findsOneWidget);
    });
  });

  group('Series detail', () {
    testWidgets('opens next to the list on a wide window', (tester) async {
      final backend = seriesBackend();
      final app = await openSeries(tester, backend);
      expect(find.text('Select a series'), findsOneWidget);

      await tester.tap(find.text('Kings'));
      await tester.pumpAndSettle();

      expect(app.location, '/series/detail?name=Kings');
      expect(find.text('Select a series'), findsNothing);
      // The list is still there, with the open series selected.
      expect(find.text('Queens'), findsOneWidget);
      // Default view: the 3 missing coins, dimmed, each with an Add button.
      expect(find.byType(CoinCard), findsNWidgets(3));
      expect(find.byTooltip('Add King 2 to collection'), findsOneWidget);
      expect(find.text('King 1'), findsNothing);
      final params = backend.api
          .to('/me/series/coins')
          .last
          .url
          .queryParameters;
      expect(params['name'], 'Kings');
      expect(params['status'], 'missing');
    });

    testWidgets('the switch shows owned or all coins', (tester) async {
      final backend = seriesBackend();
      final app = await openSeries(
        tester,
        backend,
        path: '/series/detail?name=Kings',
      );

      await tester.tap(find.text('Owned'));
      await tester.pumpAndSettle();
      expect(app.location, '/series/detail?name=Kings&status=owned');
      expect(find.byType(CoinCard), findsOneWidget);
      expect(find.text('King 1'), findsOneWidget);
      expect(find.byTooltip('Add King 1 to collection'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.byType(CoinCard), findsNWidgets(4));
    });

    testWidgets('header shows the progress of the open series', (tester) async {
      await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Dukes',
      );

      // Dukes is not in the "mine" list; the header still knows its progress.
      expect(find.text('0 / 3 · 0%'), findsOneWidget);
      expect(find.byType(CoinCard), findsNWidgets(3));
    });

    testWidgets('a complete series says so', (tester) async {
      await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Queens',
      );

      expect(find.text('You own every coin of this series'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsWidgets);
    });

    testWidgets('no owned coins offers to show the missing ones', (
      tester,
    ) async {
      final app = await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Dukes&status=owned',
      );

      expect(
        find.text("You don't own any coin of this series yet"),
        findsOneWidget,
      );
      await tester.tap(find.text('Show missing coins'));
      await tester.pumpAndSettle();
      expect(app.location, startsWith('/series/detail?name=Dukes'));
      expect(find.byType(CoinCard), findsNWidgets(3));
    });

    testWidgets('an unknown series shows "Series not found"', (tester) async {
      await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Nope',
      );

      expect(find.text('Series not found'), findsOneWidget);
    });

    testWidgets('cards open the coin page', (tester) async {
      final app = await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Kings&status=owned',
      );

      await tester.tap(find.byType(CoinCard));
      await tester.pumpAndSettle();
      expect(app.location, '/coins/1');
    });

    testWidgets('long series are paginated', (tester) async {
      final backend = FakeBackend(
        coins: [
          for (var i = 1; i <= 30; i++)
            FakeBackend.coin(i, 'Coin $i', series: 'Big'),
        ],
      );
      final app = await openSeries(
        tester,
        backend,
        path: '/series/detail?name=Big',
      );
      expect(find.byType(CoinCard), findsWidgets);

      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -6000),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(app.location, '/series/detail?name=Big&page=2');
      expect(
        backend.api.to('/me/series/coins').last.url.queryParameters['page'],
        '2',
      );
    });
  });

  group('Missing coin cards', () {
    testWidgets('keep full-contrast text and an Add button clear of it', (
      tester,
    ) async {
      await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Kings',
      );

      final card = find.ancestor(
        of: find.text('King 2'),
        matching: find.byType(CoinCard),
      );
      final label = find.descendant(of: card, matching: find.text('Missing'));
      expect(label, findsOneWidget);
      // Only the picture is faded, never the texts.
      for (final text in [find.text('King 2'), label]) {
        expect(
          find.ancestor(of: text, matching: find.byType(Opacity)),
          findsNothing,
        );
      }
      final add = tester.getRect(
        find.ancestor(
          of: find.byTooltip('Add King 2 to collection'),
          matching: find.byType(IconButton),
        ),
      );
      expect(add.overlaps(tester.getRect(label)), isFalse);
      // The tap target, not just the visible 40dp circle.
      expect(add.width, greaterThanOrEqualTo(48));
    });

    testWidgets('a guest is invited to sign in inside the Series tab', (
      tester,
    ) async {
      final app = await pumpApp(tester, seriesBackend().api);
      app.go('/series/detail?name=Kings');
      await tester.pumpAndSettle();

      expect(app.location, '/series/detail?name=Kings');
      expect(
        find.text('Sign in to track your progress in each series'),
        findsOneWidget,
      );
    });
  });

  group('Adding a missing coin', () {
    testWidgets('Add saves the entry and the series updates in place', (
      tester,
    ) async {
      final backend = seriesBackend();
      await openSeries(tester, backend, path: '/series/detail?name=Kings');
      expect(find.text('1 / 4 · 25%'), findsWidgets);

      await tester.tap(find.byTooltip('Add King 2 to collection'));
      await tester.pumpAndSettle();
      expect(find.text('Add to collection'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(backend.itemsOf(2), hasLength(1));
      expect(find.text('Added to your collection'), findsOneWidget);
      // The coin left the "missing" view and the progress went up.
      expect(find.byType(CoinCard), findsNWidgets(2));
      expect(find.text('King 2'), findsNothing);
      expect(find.text('2 / 4 · 50%'), findsWidgets);
    });

    testWidgets('completing a series marks it complete', (tester) async {
      final backend = FakeBackend(
        coins: [FakeBackend.coin(1, 'Only', series: 'Tiny')],
        items: [],
      );
      await openSeries(tester, backend, path: '/series/detail?name=Tiny');

      await tester.tap(find.byTooltip('Add Only to collection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('You own every coin of this series'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsWidgets);
    });
  });

  group('Responsive list-detail', () {
    testWidgets('narrow window: the list, then one series with Back', (
      tester,
    ) async {
      final app = await openSeries(tester, seriesBackend(), width: 400);
      expect(find.text('Select a series'), findsNothing);

      await tester.tap(find.text('Kings'));
      await tester.pumpAndSettle();

      expect(app.location, '/series/detail?name=Kings');
      // Only the detail is visible: no list tiles, no search box.
      expect(find.byType(SearchBar), findsNothing);
      expect(find.text('Queens'), findsNothing);

      await tester.tap(find.byTooltip('Back to series'));
      await tester.pumpAndSettle();
      expect(app.location, '/series');
      expect(find.byType(SearchBar), findsOneWidget);
      expect(find.text('Queens'), findsOneWidget);
    });

    testWidgets('going back keeps the search and the scope', (tester) async {
      final app = await openSeries(
        tester,
        seriesBackend(),
        path: '/series?q=duk&scope=all',
        width: 400,
      );

      await tester.tap(find.text('Dukes'));
      await tester.pumpAndSettle();
      expect(app.location, '/series/detail?q=duk&scope=all&name=Dukes');

      await tester.tap(find.byTooltip('Back to series'));
      await tester.pumpAndSettle();
      expect(app.location, '/series?q=duk&scope=all');
      expect(
        tester.widget<SearchBar>(find.byType(SearchBar)).controller!.text,
        'duk',
      );
    });

    testWidgets('narrowing from two panes keeps the open series visible', (
      tester,
    ) async {
      final app = await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Kings',
      );
      expect(find.byType(SearchBar), findsOneWidget);
      expect(find.text('Queens'), findsOneWidget);

      tester.view.physicalSize = const Size(400, 800);
      await tester.pumpAndSettle();

      expect(app.location, '/series/detail?name=Kings');
      expect(find.byType(SearchBar), findsNothing);
      expect(find.byTooltip('Back to series'), findsOneWidget);
      expect(find.byType(CoinCard), findsNWidgets(3));
    });

    testWidgets('widening from the list adds the list and a placeholder', (
      tester,
    ) async {
      await openSeries(tester, seriesBackend(), width: 400);
      expect(find.text('Select a series'), findsNothing);

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpAndSettle();

      expect(find.text('Select a series'), findsOneWidget);
      expect(find.text('Kings'), findsOneWidget);
    });

    testWidgets('the list pane is 360dp on expanded and 412dp on large', (
      tester,
    ) async {
      await openSeries(tester, seriesBackend(), width: 1000);
      final expanded = tester.getSize(find.byType(SearchBar)).width;

      await openSeries(tester, seriesBackend(), width: 1400);
      final large = tester.getSize(find.byType(SearchBar)).width;

      expect(large, greaterThan(expanded));
      // Pane width minus the 24dp margin on both sides (list pane padding).
      expect(expanded, 360 - 2 * 24);
      expect(large, 412 - 2 * 24);
    });

    testWidgets('no overflow at any breakpoint or at 200% text', (
      tester,
    ) async {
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
        await openSeries(
          tester,
          seriesBackend(),
          path: '/series/detail?name=Kings&status=all',
          width: width,
        );
        expect(tester.takeException(), isNull, reason: 'detail at $width');
        await openSeries(tester, seriesBackend(), width: width);
        expect(tester.takeException(), isNull, reason: 'list at $width');
      }

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openSeries(
        tester,
        seriesBackend(),
        path: '/series/detail?name=Kings&status=all',
        width: 360,
      );
      expect(tester.takeException(), isNull);
      await openSeries(tester, seriesBackend(), width: 360);
      expect(tester.takeException(), isNull);
    });
  });

  group('Links to series', () {
    testWidgets(
      'the series on a coin page opens the series for signed-in users',
      (tester) async {
        final backend = seriesBackend();
        final app = await openSeries(tester, backend, path: '/coins/2');

        await tester.tap(find.text('Kings'));
        await tester.pumpAndSettle();

        expect(app.location, '/series/detail?name=Kings');
        expect(find.byType(CoinCard), findsNWidgets(3));
      },
    );
  });
}
