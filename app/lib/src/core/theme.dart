import 'package:material_ui/material_ui.dart';

/// Warm gold seed color of the coin theme.
const Color _seedColor = Color(0xFF8A6A00);

/// Builds the Material 3 theme for [brightness].
///
/// All colors come from the [ColorScheme] roles generated from one seed.
/// Typography and component styles stay at the Material 3 defaults.
ThemeData buildTheme(Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: _seedColor,
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: colorScheme,
    useMaterial3: true,
    // Desktop and web default to small, dense controls; keep touch targets at
    // least 48dp everywhere (see app/MATERIAL.md).
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
  );
}
