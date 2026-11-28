import 'package:coin_shelf/src/core/ui/adaptive_scaffold.dart';
import 'package:coin_shelf/src/core/ui/coin_shelf_logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pumpAt(
  WidgetTester tester,
  double width, {
  int selected = 0,
  ValueChanged<int>? onSelected,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: AdaptiveScaffold(
        destinations: const [
          AdaptiveDestination(
            label: 'One',
            icon: Icons.looks_one_outlined,
            selectedIcon: Icons.looks_one,
          ),
          AdaptiveDestination(
            label: 'Two',
            icon: Icons.looks_two_outlined,
            selectedIcon: Icons.looks_two,
          ),
          AdaptiveDestination(
            label: 'Three',
            icon: Icons.looks_3_outlined,
            selectedIcon: Icons.looks_3,
          ),
        ],
        selectedIndex: selected,
        onSelected: onSelected ?? (_) {},
        body: const Text('content'),
      ),
    ),
  );
}

void main() {
  testWidgets('shows only a NavigationBar at 599dp', (tester) async {
    await pumpAt(tester, 599);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('shows only a collapsed NavigationRail at 600dp', (tester) async {
    await pumpAt(tester, 600);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isFalse);
  });

  testWidgets('keeps a collapsed rail at 1199dp', (tester) async {
    await pumpAt(tester, 1199);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isFalse);
  });

  testWidgets('shows an extended NavigationRail at 1200dp', (tester) async {
    await pumpAt(tester, 1200);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isTrue);
  });

  testWidgets('shows no logo next to the NavigationBar', (tester) async {
    await pumpAt(tester, 599);
    expect(find.byType(CoinShelfLogo), findsNothing);
  });

  testWidgets('shows the logo without a name on a collapsed rail', (
    tester,
  ) async {
    await pumpAt(tester, 700);
    expect(find.byType(CoinShelfLogo), findsOneWidget);
    expect(find.text('Coin Shelf'), findsNothing);
  });

  testWidgets('shows the logo and the name on an extended rail', (
    tester,
  ) async {
    await pumpAt(tester, 1400);
    expect(find.byType(CoinShelfLogo), findsOneWidget);
    expect(find.text('Coin Shelf'), findsOneWidget);
  });

  for (final width in [400.0, 700.0, 1400.0]) {
    testWidgets('shows the body and reports taps at ${width}dp', (
      tester,
    ) async {
      int? tapped;
      await pumpAt(tester, width, onSelected: (i) => tapped = i);
      expect(find.text('content'), findsOneWidget);
      await tester.tap(find.text('Two'));
      expect(tapped, 1);
    });
  }
}
