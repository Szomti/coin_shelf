import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/ui/account_screen.dart';
import '../features/auth/ui/login_screen.dart';
import '../features/auth/ui/register_screen.dart';
import '../features/catalog/ui/catalog_screen.dart';
import '../features/coin_detail/ui/coin_detail_screen.dart';
import '../features/collection/ui/collection_screen.dart';
import '../features/series/ui/series_screen.dart';
import '../features/series/ui/series_url_state.dart';
import 'auth/session_controller.dart';
import 'ui/app_shell.dart';

/// Paths that only signed-in users may open.
///
/// My collection and Series are not here: guests stay in those tabs and see a
/// sign-in prompt there, so the selected tab does not jump to Sign in.
const _protectedPrefixes = ['/account'];

/// Provides the app router.
///
/// Guests opening a protected path are sent to `/login?from=<path>`, and a
/// signed-in user opening `/login` or `/register` is sent back to `from`.
final routerProvider = Provider<GoRouter>((ref) {
  // A coin opened with `push` must still appear in the browser address bar, so
  // the link can be copied and reopened.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final sessionChanges = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => sessionChanges.value++);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: sessionChanges,
    redirect: (context, state) => redirectFor(
      signedIn: ref.read(sessionProvider) != null,
      location: state.uri,
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                    CatalogScreen(queryParameters: state.uri.queryParameters),
                routes: [
                  GoRoute(
                    path: 'coins/:id',
                    builder: (context, state) => CoinDetailScreen(
                      coinId: int.tryParse(state.pathParameters['id'] ?? ''),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/collection',
                builder: (context, state) => CollectionScreen(
                  queryParameters: state.uri.queryParameters,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              // The list and a series share one page key, so moving between
              // them updates the same screen (scroll position, search text).
              GoRoute(path: '/series', pageBuilder: _seriesPage),
              GoRoute(path: '/series/detail', pageBuilder: _seriesPage),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/account',
                builder: (context, state) => const AccountScreen(),
              ),
              GoRoute(
                path: '/login',
                builder: (context, state) =>
                    LoginScreen(from: state.uri.queryParameters['from']),
              ),
              GoRoute(
                path: '/register',
                builder: (context, state) =>
                    RegisterScreen(from: state.uri.queryParameters['from']),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    sessionChanges.dispose();
  });
  return router;
});

Page<void> _seriesPage(BuildContext context, GoRouterState state) =>
    NoTransitionPage<void>(
      key: const ValueKey('series'),
      child: SeriesScreen(
        state: SeriesUrlState.fromParameters(state.uri.queryParameters),
      ),
    );

/// Returns the path to redirect to for [location], or `null` to stay.
///
/// Exposed for testing.
@visibleForTesting
String? redirectFor({required bool signedIn, required Uri location}) {
  final path = location.path;
  if (!signedIn) {
    final protected = _protectedPrefixes.any(
      (prefix) => path == prefix || path.startsWith('$prefix/'),
    );
    if (protected) {
      return Uri(
        path: '/login',
        queryParameters: {'from': location.toString()},
      ).toString();
    }
    return null;
  }
  if (path == '/login' || path == '/register') {
    return _safeFrom(location.queryParameters['from']);
  }
  return null;
}

/// Accepts only in-app absolute paths, so `from` cannot cause an open redirect.
String _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return '/collection';
  }
  return from;
}
