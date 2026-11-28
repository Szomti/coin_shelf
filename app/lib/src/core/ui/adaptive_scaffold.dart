import 'package:material_ui/material_ui.dart';

import 'coin_shelf_logo.dart';
import 'layout_tokens.dart';

/// One top-level navigation target.
class AdaptiveDestination {
  /// Creates a destination.
  const AdaptiveDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  /// Text shown under or next to the icon.
  final String label;

  /// Icon of the unselected destination.
  final IconData icon;

  /// Icon of the selected destination.
  final IconData selectedIcon;
}

/// Page frame that picks the navigation component from the window width.
///
/// Compact windows get a bottom [NavigationBar], medium and expanded windows a
/// collapsed [NavigationRail], large and extra-large windows an extended rail.
/// The bar and the rail are never shown together.
class AdaptiveScaffold extends StatelessWidget {
  /// Creates the scaffold around [body].
  const AdaptiveScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
  });

  /// Navigation targets (3-5 for the bar).
  final List<AdaptiveDestination> destinations;

  /// Index of the selected destination.
  final int selectedIndex;

  /// Called with the index of the tapped destination.
  final ValueChanged<int> onSelected;

  /// Content of the selected destination.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final widthClass = context.widthClass;
    if (widthClass == WindowWidthClass.compact) {
      return Scaffold(
        body: SafeArea(child: body),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label,
              ),
          ],
        ),
      );
    }

    final extended = widthClass.isAtLeast(WindowWidthClass.large);
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
                child: extended
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CoinShelfLogo(),
                          const SizedBox(width: Spacing.md),
                          Text(
                            'Coin Shelf',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      )
                    : const CoinShelfLogo(),
              ),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
