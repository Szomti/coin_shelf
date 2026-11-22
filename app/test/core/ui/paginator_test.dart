import 'package:coin_shelf/src/core/ui/paginator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('pageWindow', () {
    test('lists every page when there are few', () {
      expect(pageWindow(1, 3), [1, 2, 3]);
      expect(pageWindow(2, 5), [1, 2, 3, 4, 5]);
    });

    test('collapses distant pages into gaps', () {
      expect(pageWindow(1, 20), [1, 2, null, 20]);
      expect(pageWindow(10, 20), [1, null, 9, 10, 11, null, 20]);
      expect(pageWindow(20, 20), [1, null, 19, 20]);
    });

    test('shows a lone missing page instead of a gap', () {
      expect(pageWindow(4, 9), [1, 2, 3, 4, 5, null, 9]);
    });
  });

  Future<void> pump(
    WidgetTester tester, {
    required double width,
    required int page,
    required int total,
    required ValueChanged<int> onSelected,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Paginator(
            page: page,
            totalPages: total,
            onPageSelected: onSelected,
          ),
        ),
      ),
    );
  }

  testWidgets('is hidden for a single page', (tester) async {
    await pump(tester, width: 800, page: 1, total: 1, onSelected: (_) {});
    expect(find.text('Next'), findsNothing);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('wide: numbers, Previous and Next report the page', (
    tester,
  ) async {
    int? selected;
    await pump(
      tester,
      width: 800,
      page: 5,
      total: 10,
      onSelected: (n) => selected = n,
    );

    await tester.tap(find.text('Next'));
    expect(selected, 6);
    await tester.tap(find.text('Previous'));
    expect(selected, 4);
    await tester.tap(find.text('10'));
    expect(selected, 10);
  });

  testWidgets('first page disables Previous, last page disables Next', (
    tester,
  ) async {
    await pump(tester, width: 800, page: 1, total: 3, onSelected: (_) {});
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Previous'))
          .onPressed,
      isNull,
    );
    await pump(tester, width: 800, page: 3, total: 3, onSelected: (_) {});
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Next'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('compact: shows "Page x of y" with icon buttons', (tester) async {
    int? selected;
    await pump(
      tester,
      width: 360,
      page: 2,
      total: 7,
      onSelected: (n) => selected = n,
    );

    expect(find.text('Page 2 of 7'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    expect(selected, 3);
    expect(tester.takeException(), isNull);
  });
}
