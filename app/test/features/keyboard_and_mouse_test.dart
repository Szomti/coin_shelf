import 'package:coin_shelf/src/core/ui/coin_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fake_backend.dart';

SearchBar searchBar(WidgetTester tester, {String? hint}) {
  final finder = find.byType(SearchBar, skipOffstage: false);
  final bars = tester.widgetList<SearchBar>(finder);
  return hint == null
      ? bars.first
      : bars.firstWhere((b) => (b.hintText ?? '') == hint);
}

Future<bool> pressSlash(WidgetTester tester) =>
    tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');

Future<void> pressCtrlK(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

FakeBackend entryBackend() => FakeBackend(
  items: [FakeBackend.item(1, 7, 2, price: 1500, notes: 'First')],
);

void main() {
  group('Search shortcuts', () {
    testWidgets('/ focuses the catalogue search box', (tester) async {
      await pumpApp(tester, catalogApi([catalogCoin(1)]));
      expect(searchBar(tester).focusNode!.hasFocus, isFalse);

      await pressSlash(tester);
      await tester.pump();

      expect(searchBar(tester).focusNode!.hasFocus, isTrue);
    });

    testWidgets('Ctrl+K focuses the search box, even while typing elsewhere', (
      tester,
    ) async {
      await pumpApp(tester, catalogApi([catalogCoin(1)]));

      await tester.tap(find.widgetWithText(TextField, 'From'));
      await tester.pump();
      expect(searchBar(tester).focusNode!.hasFocus, isFalse);

      await pressCtrlK(tester);

      expect(searchBar(tester).focusNode!.hasFocus, isTrue);
    });

    testWidgets('/ is typed normally inside a text field', (tester) async {
      await pumpApp(tester, catalogApi([catalogCoin(1)]));
      await tester.tap(find.widgetWithText(TextField, 'From'));
      await tester.pump();

      // The shortcut is ignored, so the key reaches the text field.
      final handled = await pressSlash(tester);

      expect(handled, isFalse);
      expect(searchBar(tester).focusNode!.hasFocus, isFalse);
    });

    testWidgets('on the Series tab it focuses the series search', (
      tester,
    ) async {
      final backend = FakeBackend(
        coins: [FakeBackend.coin(1, 'King', series: 'Kings')],
        items: [FakeBackend.item(1, 1, 1)],
      );
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/series');
      await tester.pumpAndSettle();

      await pressSlash(tester);
      await tester.pump();

      expect(
        searchBar(tester, hint: 'Search series').focusNode!.hasFocus,
        isTrue,
      );
      expect(
        searchBar(tester, hint: 'Search coins').focusNode!.hasFocus,
        isFalse,
        reason: 'the catalogue tab is in the background',
      );
    });

    testWidgets('does nothing while a coin page covers the search box', (
      tester,
    ) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await pressSlash(tester);
      await tester.pump();

      expect(searchBar(tester).focusNode!.hasFocus, isFalse);
    });

    testWidgets('Esc clears the search text, a second Esc leaves the box', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)]);
      final app = await pumpApp(tester, api);
      app.go('/?q=silver');
      await tester.pumpAndSettle();
      await pressSlash(tester);
      await tester.pump();
      expect(searchBar(tester).controller!.text, 'silver');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(searchBar(tester).controller!.text, isEmpty);
      expect(app.location, '/');
      expect(searchBar(tester).focusNode!.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(searchBar(tester).focusNode!.hasFocus, isFalse);
    });
  });

  group('Keyboard navigation', () {
    testWidgets('Tab reaches a coin card and Enter opens it', (tester) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api);

      var reached = false;
      for (var i = 0; i < 60 && !reached; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focus = FocusManager.instance.primaryFocus?.context;
        reached = focus?.findAncestorWidgetOfExactType<CoinCard>() != null;
      }
      expect(reached, isTrue, reason: 'a card can be focused with Tab');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(app.location, '/coins/7');
    });

    testWidgets('Esc closes the add dialog', (tester) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add to collection'));
      await tester.tap(find.text('Add to collection'));
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Notes'), findsNothing);
      expect(backend.items, isEmpty);
    });

    testWidgets('Esc closes the delete confirmation', (tester) async {
      final backend = entryBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();
      expect(find.text('Remove this entry?'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Remove this entry?'), findsNothing);
      expect(backend.items, hasLength(1));
    });

    testWidgets('Esc closes the filter sheets', (tester) async {
      for (final width in [400.0, 700.0]) {
        await pumpApp(tester, catalogApi([catalogCoin(1)]), width: width);
        await tester.tap(find.text('Filters'));
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsOneWidget, reason: 'width $width');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsNothing, reason: 'width $width');
      }
    });

    testWidgets('Esc closes the sort menu', (tester) async {
      await pumpApp(tester, catalogApi([catalogCoin(1)]));
      await tester.tap(find.text('Title A–Z'));
      await tester.pumpAndSettle();
      expect(find.text('Year, newest first'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Year, newest first'), findsNothing);
    });
  });

  group('Right click on an entry', () {
    Future<void> rightClick(WidgetTester tester, Finder target) async {
      await tester.tap(target, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
    }

    testWidgets('opens a menu whose Edit opens the edit dialog', (
      tester,
    ) async {
      final backend = entryBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await rightClick(tester, find.textContaining('×2'));
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit entry'), findsOneWidget);
    });

    testWidgets('Delete from the menu asks for confirmation', (tester) async {
      final backend = entryBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await rightClick(tester, find.textContaining('×2'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Remove this entry?'), findsOneWidget);

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(backend.items, isEmpty);
    });

    testWidgets('Esc closes the context menu without acting', (tester) async {
      final backend = entryBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();

      await rightClick(tester, find.textContaining('×2'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsNothing);
      expect(backend.items, hasLength(1));
    });
  });

  group('State survives a window resize', () {
    testWidgets('catalogue scroll position is kept', (tester) async {
      final api = catalogApi([for (var i = 1; i <= 24; i++) catalogCoin(i)]);
      await pumpApp(tester, api, width: 500);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -800));
      await tester.pumpAndSettle();
      // The results list, not the filter panel (which is also scrollable).
      double offset() => tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .pixels;
      final before = offset();
      expect(before, greaterThan(100));

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpAndSettle();

      expect(offset(), greaterThan(0), reason: 'not reset to the top');
    });

    testWidgets('an open entry form keeps its text across layouts', (
      tester,
    ) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/coins/7');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add to collection'));
      await tester.tap(find.text('Add to collection'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Notes'),
        'half written',
      );

      tester.view.physicalSize = const Size(400, 800);
      await tester.pumpAndSettle();

      expect(find.text('half written'), findsOneWidget);
      expect(tester.getSize(find.byType(Dialog)).width, 400);

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpAndSettle();
      expect(find.text('half written'), findsOneWidget);
    });

    testWidgets('filters and page come back from the URL after a resize', (
      tester,
    ) async {
      final api = catalogApi([catalogCoin(1)], total: 100);
      final app = await pumpApp(tester, api, width: 400);
      app.go('/?type=collector&page=2');
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(1200, 800);
      await tester.pumpAndSettle();

      expect(app.location, '/?type=collector&page=2');
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Collector'))
            .selected,
        isTrue,
      );
    });
  });

  group('Large text', () {
    testWidgets('navigation and screens fit at 200% on every nav layout', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final width in [360.0, 700.0, 1000.0, 1400.0]) {
        final backend = FakeBackend(
          items: [FakeBackend.item(1, 7, 2, price: 1500, notes: 'First')],
        );
        final app = await pumpApp(
          tester,
          backend.api,
          signedIn: true,
          width: width,
        );
        for (final path in [
          '/',
          '/collection',
          '/series',
          '/account',
          '/coins/7',
        ]) {
          app.go(path);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$path at $width');
        }
      }
    });
  });
}
