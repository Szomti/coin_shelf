import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/session_controller.dart';
import 'adaptive_scaffold.dart';

/// Frame of the four top-level tabs, built around the router's shell.
class AppShell extends ConsumerWidget {
  /// Creates the shell around [navigationShell].
  const AppShell({super.key, required this.navigationShell});

  /// Router state of the tab branches; keeps each tab's state alive.
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(sessionProvider) != null;
    return AdaptiveScaffold(
      destinations: [
        const AdaptiveDestination(
          label: 'Catalog',
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view,
        ),
        const AdaptiveDestination(
          label: 'My collection',
          icon: Icons.collections_bookmark_outlined,
          selectedIcon: Icons.collections_bookmark,
        ),
        const AdaptiveDestination(
          label: 'Series',
          icon: Icons.checklist_outlined,
          selectedIcon: Icons.checklist,
        ),
        AdaptiveDestination(
          label: signedIn ? 'Account' : 'Sign in',
          icon: signedIn ? Icons.person_outline : Icons.login_outlined,
          selectedIcon: signedIn ? Icons.person : Icons.login,
        ),
      ],
      selectedIndex: navigationShell.currentIndex,
      onSelected: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      ),
      body: navigationShell,
    );
  }
}
