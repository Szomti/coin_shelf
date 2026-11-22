import 'package:coin_shelf/src/core/ui/layout_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WindowWidthClass.fromWidth', () {
    test('uses Material 3 breakpoints', () {
      expect(WindowWidthClass.fromWidth(0), WindowWidthClass.compact);
      expect(WindowWidthClass.fromWidth(599.9), WindowWidthClass.compact);
      expect(WindowWidthClass.fromWidth(600), WindowWidthClass.medium);
      expect(WindowWidthClass.fromWidth(839.9), WindowWidthClass.medium);
      expect(WindowWidthClass.fromWidth(840), WindowWidthClass.expanded);
      expect(WindowWidthClass.fromWidth(1199.9), WindowWidthClass.expanded);
      expect(WindowWidthClass.fromWidth(1200), WindowWidthClass.large);
      expect(WindowWidthClass.fromWidth(1599.9), WindowWidthClass.large);
      expect(WindowWidthClass.fromWidth(1600), WindowWidthClass.extraLarge);
    });

    test('isAtLeast compares classes', () {
      expect(WindowWidthClass.large.isAtLeast(WindowWidthClass.expanded), true);
      expect(WindowWidthClass.medium.isAtLeast(WindowWidthClass.medium), true);
      expect(
        WindowWidthClass.compact.isAtLeast(WindowWidthClass.medium),
        false,
      );
    });
  });

  group('WindowHeightClass.fromHeight', () {
    test('uses Material 3 breakpoints', () {
      expect(WindowHeightClass.fromHeight(479), WindowHeightClass.compact);
      expect(WindowHeightClass.fromHeight(480), WindowHeightClass.medium);
      expect(WindowHeightClass.fromHeight(899), WindowHeightClass.medium);
      expect(WindowHeightClass.fromHeight(900), WindowHeightClass.expanded);
    });
  });

  group('LayoutTokens', () {
    test('margin is 16dp on compact and 24dp otherwise', () {
      expect(LayoutTokens.marginFor(WindowWidthClass.compact), 16);
      expect(LayoutTokens.marginFor(WindowWidthClass.medium), 24);
      expect(LayoutTokens.marginFor(WindowWidthClass.extraLarge), 24);
    });

    test('fixed pane is 360dp on expanded and 412dp from large', () {
      expect(LayoutTokens.fixedPaneWidthFor(WindowWidthClass.expanded), 360);
      expect(LayoutTokens.fixedPaneWidthFor(WindowWidthClass.large), 412);
      expect(LayoutTokens.fixedPaneWidthFor(WindowWidthClass.extraLarge), 412);
    });
  });
}
