import 'dart:convert';

import 'package:coin_shelf/src/core/ui/coin_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../support/app_harness.dart';
import '../support/fake_backend.dart';

Finder field(String label) => find.widgetWithText(TextFormField, label);

Map<String, Object?> sentBody(FakeBackend backend, String method) =>
    (jsonDecode(
      backend.api.requests.lastWhere((r) => r.method == method).body,
    ) as Map).cast();

Future<AppHarness> openCoin(
  WidgetTester tester,
  FakeBackend backend, {
  double width = 1000,
}) async {
  final app = await pumpApp(tester, backend.api, signedIn: true, width: width);
  app.go('/coins/7');
  await tester.pumpAndSettle();
  return app;
}

Future<void> openAddDialog(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Add to collection'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add to collection'));
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  group('Add entry', () {
    testWidgets('saves a new entry and the section updates without reload', (
      tester,
    ) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      expect(find.text("You don't own this coin yet"), findsOneWidget);

      await openAddDialog(tester);
      expect(find.text('Add to collection'), findsWidgets);
      expect(
        tester.widget<TextFormField>(field('Quantity')).controller!.text,
        '1',
      );
      await tester.enterText(field('Quantity'), '3');
      await tester.enterText(field('Price paid (PLN)'), '12,50');
      await tester.enterText(field('Notes'), 'From a fair');
      await save(tester);

      expect(sentBody(backend, 'POST'), {
        'coinId': 7,
        'quantity': 3,
        'acquiredOn': null,
        'pricePaidMinor': 1250,
        'notes': 'From a fair',
      });
      expect(find.text('Added to your collection'), findsOneWidget);
      expect(find.text('You own 3 · spent 12.50 zł'), findsOneWidget);
      expect(find.text('From a fair'), findsOneWidget);
      // Dialog closed.
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('validates the fields and sends nothing while invalid', (
      tester,
    ) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);

      await tester.enterText(field('Quantity'), '0');
      await tester.enterText(field('Price paid (PLN)'), 'abc');
      await save(tester);

      expect(find.text('Quantity must be between 1 and 9999.'), findsOneWidget);
      expect(find.text('Enter an amount like 12.50.'), findsOneWidget);
      expect(backend.api.requests.where((r) => r.method == 'POST'), isEmpty);

      await tester.enterText(field('Quantity'), '');
      await tester.pump();
      expect(find.text('Quantity is required.'), findsOneWidget);
    });

    testWidgets('the date picker fills "Acquired on" and can be cleared', (
      tester,
    ) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);

      await tester.tap(field('Acquired on'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final today = DateTime.utc(now.year, now.month, now.day);
      final shown = tester
          .widget<TextFormField>(field('Acquired on'))
          .controller!
          .text;
      expect(shown, isNotEmpty);

      await save(tester);
      expect(sentBody(backend, 'POST')['acquiredOn'], formatDate(today));

      // Open again and clear the date.
      await openAddDialog(tester);
      await tester.tap(field('Acquired on'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear date'));
      await tester.pump();
      expect(
        tester.widget<TextFormField>(field('Acquired on')).controller!.text,
        isEmpty,
      );
    });

    testWidgets('server field errors appear at the fields', (tester) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);
      await tester.enterText(field('Price paid (PLN)'), '5');

      backend.failNext = (
        status: 400,
        body: {
          'message': 'Validation failed',
          'fieldErrors': {
            'acquiredOn': 'Date is too early.',
            'pricePaidMinor': 'Price is too high.',
          },
        },
      );
      await save(tester);

      expect(find.text('Date is too early.'), findsOneWidget);
      expect(find.text('Price is too high.'), findsOneWidget);
      expect(find.text('Validation failed'), findsNothing);
      expect(find.text('Notes'), findsOneWidget, reason: 'dialog stays open');

      await tester.enterText(field('Price paid (PLN)'), '6');
      await tester.pump();
      expect(find.text('Price is too high.'), findsNothing);
    });

    testWidgets('a server failure is shown in the dialog', (tester) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);

      backend.failNext = (status: 500, body: {'message': 'x'});
      await save(tester);

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(backend.items, isEmpty);
    });

    testWidgets('Enter in the quantity field saves', (tester) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);

      await tester.enterText(field('Quantity'), '2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(backend.items.single.quantity, 2);
    });

    testWidgets('Cancel closes the dialog without saving', (tester) async {
      final backend = FakeBackend();
      await openCoin(tester, backend);
      await openAddDialog(tester);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Notes'), findsNothing);
      expect(backend.items, isEmpty);
    });

    testWidgets('regular dialog is at most 560dp wide', (tester) async {
      final backend = FakeBackend();
      await openCoin(tester, backend, width: 1600);
      await openAddDialog(tester);

      // The first Material under Dialog is the dialog surface itself.
      final surface = tester.getSize(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(surface.width, lessThanOrEqualTo(560));
      expect(surface.width, greaterThan(300));
    });

    testWidgets('compact window uses a full-screen dialog with Save on top', (
      tester,
    ) async {
      final backend = FakeBackend();
      await openCoin(tester, backend, width: 400);
      await openAddDialog(tester);

      final dialog = tester.getSize(find.byType(Dialog));
      expect(dialog.width, 400);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Save')),
        findsOneWidget,
      );

      await tester.enterText(field('Quantity'), '4');
      await save(tester);
      expect(backend.items.single.quantity, 4);
    });

    testWidgets('full-screen dialog survives 200% text without overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final backend = FakeBackend();
      await openCoin(tester, backend, width: 360);
      await openAddDialog(tester);

      expect(tester.takeException(), isNull);
    });
  });

  group('Edit and delete', () {
    FakeBackend withEntry() => FakeBackend(
      items: [
        FakeBackend.item(
          1,
          7,
          2,
          price: 1500,
          date: DateTime.utc(2024, 3, 5),
          notes: 'First',
        ),
      ],
    );

    testWidgets('edit prefills the form and saves with PUT', (tester) async {
      final backend = withEntry();
      await openCoin(tester, backend);

      await tester.tap(find.byTooltip('Edit entry'));
      await tester.pumpAndSettle();
      expect(find.text('Edit entry'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(field('Quantity')).controller!.text,
        '2',
      );
      expect(
        tester
            .widget<TextFormField>(field('Price paid (PLN)'))
            .controller!
            .text,
        '15.00',
      );
      expect(
        tester.widget<TextFormField>(field('Notes')).controller!.text,
        'First',
      );
      expect(
        tester.widget<TextFormField>(field('Acquired on')).controller!.text,
        'Mar 5, 2024',
      );

      await tester.enterText(field('Quantity'), '5');
      await save(tester);

      final put = backend.api.requests.lastWhere((r) => r.method == 'PUT');
      expect(put.url.path, '/me/collection/items/1');
      expect(sentBody(backend, 'PUT')['quantity'], 5);
      expect(sentBody(backend, 'PUT')['acquiredOn'], '2024-03-05');
      expect(find.text('Entry updated'), findsOneWidget);
      expect(find.text('You own 5 · spent 15.00 zł'), findsOneWidget);
    });

    testWidgets('delete asks for confirmation, Cancel keeps the entry', (
      tester,
    ) async {
      final backend = withEntry();
      await openCoin(tester, backend);

      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this entry?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(backend.items, hasLength(1));
      expect(backend.api.requests.where((r) => r.method == 'DELETE'), isEmpty);
    });

    testWidgets('delete removes the entry and Undo restores it', (
      tester,
    ) async {
      final backend = withEntry();
      await openCoin(tester, backend);

      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(backend.items, isEmpty);
      expect(find.text('Entry deleted'), findsOneWidget);
      expect(find.text("You don't own this coin yet"), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(backend.items, hasLength(1));
      final restored = backend.items.single;
      expect(restored.quantity, 2);
      expect(restored.pricePaidMinor, 1500);
      expect(restored.notes, 'First');
      expect(restored.acquiredOn, DateTime.utc(2024, 3, 5));
      expect(find.text('Entry restored'), findsOneWidget);
      expect(find.text('You own 2 · spent 15.00 zł'), findsOneWidget);
    });

    testWidgets('a failed delete is reported and the entry stays', (
      tester,
    ) async {
      final backend = withEntry();
      await openCoin(tester, backend);
      backend.failNext = (status: 403, body: {'message': 'Not your entry'});

      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Not your entry'), findsOneWidget);
      expect(find.text('You own 2 · spent 15.00 zł'), findsOneWidget);
    });

    testWidgets('icon buttons are at least 48dp', (tester) async {
      final backend = withEntry();
      await openCoin(tester, backend);

      final size = tester.getSize(
        find.widgetWithIcon(IconButton, Icons.edit_outlined),
      );
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  group('Views refresh after a change', () {
    testWidgets('catalogue badge and collection totals follow the change', (
      tester,
    ) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      expect(find.textContaining('Owned ×'), findsNothing);

      // Add from the detail page opened from the catalogue.
      await tester.tap(find.byType(CoinCard));
      await tester.pumpAndSettle();
      await openAddDialog(tester);
      await tester.enterText(field('Quantity'), '2');
      await tester.enterText(field('Price paid (PLN)'), '10');
      await save(tester);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(app.location, '/');
      expect(find.text('Owned ×2'), findsOneWidget);

      // The collection tab shows the coin and the totals.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('My collection'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CoinCard), findsOneWidget);
      expect(find.text('Owned ×2'), findsOneWidget);
      expect(find.text('10.00 zł'), findsWidgets);
    });
  });

  group('My collection', () {
    testWidgets('empty collection invites to browse the catalogue', (
      tester,
    ) async {
      final backend = FakeBackend();
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/collection');
      await tester.pumpAndSettle();

      expect(find.text('Your shelf is empty'), findsOneWidget);
      await tester.tap(find.text('Browse catalog'));
      await tester.pumpAndSettle();
      expect(app.location, '/');
    });

    testWidgets('shows totals, owned pieces and spending on the cards', (
      tester,
    ) async {
      final backend = FakeBackend(
        coins: [FakeBackend.coin(7, 'Coin 7'), FakeBackend.coin(8, 'Coin 8')],
        items: [
          FakeBackend.item(
            1,
            7,
            2,
            price: 1500,
            date: DateTime.utc(2024, 3, 5),
          ),
          FakeBackend.item(2, 7, 1, price: 500),
          FakeBackend.item(3, 8, 4),
        ],
      );
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/collection');
      await tester.pumpAndSettle();

      // Coins, pieces, spent.
      expect(find.text('2'), findsWidgets);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('20.00 zł'), findsOneWidget);
      expect(find.text('Owned ×3'), findsOneWidget);
      expect(find.text('Owned ×4'), findsOneWidget);
      expect(find.text('20.00 zł · Mar 5, 2024'), findsOneWidget);
    });

    testWidgets('collection-only sort options update the URL', (tester) async {
      final backend = FakeBackend(items: [FakeBackend.item(1, 7, 1)]);
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/collection');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Title A–Z'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Date acquired, newest first'));
      await tester.pumpAndSettle();

      expect(app.location, '/collection?sort=acquiredOn&order=desc');
    });

    testWidgets('a deleted entry disappears from the collection and totals', (
      tester,
    ) async {
      final backend = FakeBackend(items: [FakeBackend.item(1, 7, 3)]);
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/collection');
      await tester.pumpAndSettle();
      expect(find.byType(CoinCard), findsOneWidget);

      await tester.tap(find.byType(CoinCard));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Your shelf is empty'), findsOneWidget);
      expect(find.byType(CoinCard), findsNothing);
    });

    testWidgets('a failing totals request hides the totals only', (
      tester,
    ) async {
      final backend = FakeBackend(items: [FakeBackend.item(1, 7, 1)])
        ..statsStatus = 500;
      final app = await pumpApp(tester, backend.api, signedIn: true);
      app.go('/collection');
      await tester.pumpAndSettle();

      expect(find.text('Pieces'), findsNothing);
      expect(find.byType(CoinCard), findsOneWidget);
    });

    testWidgets('totals form a 2×2 grid on a phone, also at 200% text', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final backend = FakeBackend(items: [FakeBackend.item(1, 7, 1)]);
        final app = await pumpApp(
          tester,
          backend.api,
          signedIn: true,
          width: 360,
        );
        app.go('/collection');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'scale $scale');
        final coins = tester.getRect(find.text('Coins'));
        final pieces = tester.getRect(find.text('Pieces'));
        final spent = tester.getRect(find.text('Spent'));
        final series = tester.getRect(find.text('Series completed'));
        expect(pieces.top, coins.top, reason: 'first row');
        expect(series.top, spent.top, reason: 'second row');
        expect(spent.top, greaterThan(coins.bottom));
        // Every tile is fully inside the window, none is cut off.
        expect(series.right, lessThanOrEqualTo(360));
      }
    });

    testWidgets('a guest stays in the tab and is invited to sign in', (
      tester,
    ) async {
      final backend = FakeBackend(items: [FakeBackend.item(1, 7, 1)]);
      final app = await pumpApp(tester, backend.api);
      app.go('/collection?q=king');
      await tester.pumpAndSettle();

      expect(app.location, '/collection?q=king');
      expect(find.text('Sign in to see your collection'), findsOneWidget);
      // No request for user data is made without a session.
      expect(
        backend.api.requests.where((r) => r.url.path.startsWith('/me')),
        isEmpty,
      );

      await tester.tap(find.widgetWithText(TextButton, 'Register'));
      await tester.pumpAndSettle();
      expect(app.location, '/register?from=%2Fcollection%3Fq%3Dking');
    });

    testWidgets('totals share one row on a wide window', (tester) async {
      final backend = FakeBackend(items: [FakeBackend.item(1, 7, 1)]);
      final app = await pumpApp(
        tester,
        backend.api,
        signedIn: true,
        width: 1400,
      );
      app.go('/collection');
      await tester.pumpAndSettle();

      final tops = {
        for (final label in ['Coins', 'Pieces', 'Spent', 'Series completed'])
          tester.getTopLeft(find.text(label)).dy,
      };
      expect(tops, hasLength(1));
    });
  });
}
