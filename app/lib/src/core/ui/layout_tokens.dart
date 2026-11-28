import 'package:material_ui/material_ui.dart';

/// Material 3 window width breakpoints (in dp).
///
/// Layout decisions depend on the size of the app window, never on the device
/// type or orientation. See `app/MATERIAL.md`.
enum WindowWidthClass {
  /// Width below 600dp.
  compact,

  /// Width from 600dp to 839dp.
  medium,

  /// Width from 840dp to 1199dp.
  expanded,

  /// Width from 1200dp to 1599dp.
  large,

  /// Width of 1600dp or more.
  extraLarge;

  /// Returns the class for a window [width] in dp.
  static WindowWidthClass fromWidth(double width) {
    if (width < 600) return compact;
    if (width < 840) return medium;
    if (width < 1200) return expanded;
    if (width < 1600) return large;
    return extraLarge;
  }

  /// Whether this class is [other] or a wider one.
  bool isAtLeast(WindowWidthClass other) => index >= other.index;
}

/// Material 3 window height breakpoints (in dp).
enum WindowHeightClass {
  /// Height below 480dp.
  compact,

  /// Height from 480dp to 899dp.
  medium,

  /// Height of 900dp or more.
  expanded;

  /// Returns the class for a window [height] in dp.
  static WindowHeightClass fromHeight(double height) {
    if (height < 480) return compact;
    if (height < 900) return medium;
    return expanded;
  }
}

/// Spacing scale in dp. Use these instead of ad-hoc numbers.
abstract final class Spacing {
  /// 4dp.
  static const double xs = 4;

  /// 8dp.
  static const double sm = 8;

  /// 12dp.
  static const double md = 12;

  /// 16dp.
  static const double lg = 16;

  /// 24dp.
  static const double xl = 24;

  /// 32dp.
  static const double xxl = 32;

  /// 48dp.
  static const double xxxl = 48;
}

/// Fixed layout measurements from Material 3 (dp).
abstract final class LayoutTokens {
  /// Window margin on compact windows.
  static const double marginCompact = 16;

  /// Window margin on medium and wider windows.
  static const double marginRegular = 24;

  /// Space between two panes.
  static const double paneSpacer = 24;

  /// Width of a fixed pane on expanded windows.
  static const double fixedPaneExpanded = 360;

  /// Width of a fixed pane on large and extra-large windows.
  static const double fixedPaneLarge = 412;

  /// Maximum width of a side sheet.
  static const double sideSheetMaxWidth = 400;

  /// Maximum width of a column of mixed content (facts, lists, search box).
  static const double textMaxWidth = 640;

  /// Maximum width of running paragraphs in `bodyLarge`, which keeps them at
  /// about 60 characters per line.
  static const double readingMaxWidth = 520;

  /// Maximum width of auth forms.
  static const double formMaxWidth = 480;

  /// Maximum width of dialogs on medium and wider windows.
  static const double dialogMaxWidth = 560;

  /// Minimum distance between a dialog and the window edge.
  static const double dialogEdgeInset = 56;

  /// Minimum size of a touch target.
  static const double minTouchTarget = 48;

  /// Window margin for [widthClass].
  static double marginFor(WindowWidthClass widthClass) =>
      widthClass == WindowWidthClass.compact ? marginCompact : marginRegular;

  /// Width of a fixed pane for [widthClass].
  static double fixedPaneWidthFor(WindowWidthClass widthClass) =>
      widthClass.isAtLeast(WindowWidthClass.large)
      ? fixedPaneLarge
      : fixedPaneExpanded;
}

/// Window size shortcuts for [BuildContext].
extension WindowSize on BuildContext {
  /// Width class of the app window.
  ///
  /// Uses [MediaQuery.sizeOf], so the widget rebuilds only when the window
  /// size changes.
  WindowWidthClass get widthClass =>
      WindowWidthClass.fromWidth(MediaQuery.sizeOf(this).width);

  /// Height class of the app window.
  WindowHeightClass get heightClass =>
      WindowHeightClass.fromHeight(MediaQuery.sizeOf(this).height);

  /// Window margin for the current width class.
  double get windowMargin => LayoutTokens.marginFor(widthClass);
}
