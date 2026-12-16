import 'package:coin_shelf/src/core/ui/coin_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpUrl(WidgetTester tester, String? url) => tester.pumpWidget(
    MaterialApp(
      home: SizedBox.square(dimension: 100, child: CoinImage(url: url)),
    ),
  );

  testWidgets('shows a placeholder without a url', (tester) async {
    await pumpUrl(tester, null);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  // On the web the picture is an <img> platform view whose `src` is fixed at
  // creation, so a new url must build a new Image instead of updating the
  // old one (otherwise cached pictures stay the same between pages).
  testWidgets('rebuilds the image when the url changes', (tester) async {
    await pumpUrl(tester, 'https://example.com/a.jpg');
    final first = tester.state(find.byType(Image));

    await pumpUrl(tester, 'https://example.com/a.jpg');
    expect(tester.state(find.byType(Image)), same(first));

    await pumpUrl(tester, 'https://example.com/b.jpg');
    expect(tester.state(find.byType(Image)), isNot(same(first)));
  });
}
