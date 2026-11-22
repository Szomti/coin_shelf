import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/coin_browser.dart';
import '../../../core/ui/coin_query_url.dart';
import 'catalog_view_model.dart';

/// Paginated coin catalog (`/`).
///
/// Search, filters, sort and page are kept in the URL query
/// (`/?q=silver&type=collector&sort=year&order=desc&page=3`), so they survive a
/// refresh and the back button and can be shared as a link.
class CatalogScreen extends ConsumerWidget {
  /// Creates the screen for the URL [queryParameters].
  const CatalogScreen({super.key, required this.queryParameters});

  /// Query parameters of the current URL.
  final Map<String, String> queryParameters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = parseCoinQuery(queryParameters);
    return CoinBrowser(
      query: query,
      page: ref.watch(catalogPageProvider(query)),
      filters: ref.watch(catalogFiltersProvider),
      onQueryChanged: (next) => context.go(coinQueryLocation('/', next)),
      onOpenCoin: (coin) => context.push('/coins/${coin.id}'),
      onRetry: () {
        ref.invalidate(catalogPageProvider(query));
        ref.invalidate(catalogFiltersProvider);
      },
    );
  }
}
