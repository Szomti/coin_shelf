import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared/shared.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/ui/async_states.dart';
import '../../../core/ui/coin_browser.dart';
import '../../../core/ui/coin_query_url.dart';
import '../../../core/ui/formatters.dart';
import '../../catalog/ui/catalog_view_model.dart';
import 'collection_view_model.dart';
import 'widgets/collection_stats.dart';

/// The signed-in user's collection (`/collection`).
///
/// Browsed like the catalogue (search, filters, sort, pages in the URL), plus
/// totals above the list and the collection-only sort fields.
class CollectionScreen extends ConsumerWidget {
  /// Creates the screen for the URL [queryParameters].
  const CollectionScreen({super.key, required this.queryParameters});

  /// Query parameters of the current URL.
  final Map<String, String> queryParameters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = parseCoinQuery(queryParameters, collection: true);
    if (ref.watch(sessionProvider) == null) {
      return SignInPrompt(
        message: 'Sign in to see your collection',
        icon: Icons.collections_bookmark_outlined,
        from: coinQueryLocation('/collection', query),
      );
    }
    final entries = ref.watch(collectionPageProvider(query));
    final details = <int, String>{
      for (final e in entries.value?.items ?? const <CollectionEntry>[])
        e.coin.id: ?_detail(e),
    };

    return CoinBrowser(
      query: query,
      page: entries.whenData(_asCatalogPage),
      filters: ref.watch(catalogFiltersProvider),
      sortOptions: collectionSortOptions,
      header: CollectionStatsHeader(stats: ref.watch(collectionStatsProvider)),
      detailFor: (coin) => details[coin.id],
      emptyView: EmptyView(
        message: 'Your shelf is empty',
        icon: Icons.collections_bookmark_outlined,
        actionLabel: 'Browse catalog',
        onAction: () => context.go('/'),
      ),
      onQueryChanged: (next) =>
          context.go(coinQueryLocation('/collection', next)),
      onOpenCoin: (coin) => context.push('/coins/${coin.id}'),
      onRetry: () {
        ref.invalidate(collectionPageProvider(query));
        ref.invalidate(collectionStatsProvider);
        ref.invalidate(catalogFiltersProvider);
      },
    );
  }

  /// What the card shows besides the title: spent amount and first date.
  static String? _detail(CollectionEntry entry) {
    final parts = [
      if (entry.totalSpentMinor > 0)
        formatMinorUnits(entry.totalSpentMinor, entry.coin.currency),
      if (entry.earliestAcquiredOn != null)
        formatDay(entry.earliestAcquiredOn!),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// The collection list reuses the catalogue cards; the owned badge shows
  /// the number of pieces.
  static Page<CatalogCoin> _asCatalogPage(Page<CollectionEntry> page) =>
      Page<CatalogCoin>(
        items: [
          for (final e in page.items)
            CatalogCoin(
              id: e.coin.id,
              title: e.coin.title,
              faceValue: e.coin.faceValue,
              currency: e.coin.currency,
              coinType: e.coin.coinType,
              series: e.coin.series,
              minYear: e.coin.minYear,
              maxYear: e.coin.maxYear,
              composition: e.coin.composition,
              weightGrams: e.coin.weightGrams,
              diameterMm: e.coin.diameterMm,
              obverseThumbnailUrl: e.coin.obverseThumbnailUrl,
              reverseThumbnailUrl: e.coin.reverseThumbnailUrl,
              ownedQuantity: e.totalQuantity,
            ),
        ],
        page: page.page,
        pageSize: page.pageSize,
        totalItems: page.totalItems,
      );
}
