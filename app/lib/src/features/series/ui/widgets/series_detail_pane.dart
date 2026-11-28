import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared/shared.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/ui/async_states.dart';
import '../../../../core/ui/coin_card.dart';
import '../../../../core/ui/layout_tokens.dart';
import '../../../../core/ui/paginator.dart';
import '../../../collection/ui/widgets/collection_item_dialog.dart';
import '../series_url_state.dart';
import '../series_view_model.dart';
import 'series_list_pane.dart' show progressLabel;

/// Progress and coins of one series.
///
/// A header with the completion bar, a Missing / Owned / All switch and a grid
/// of coin cards. Missing coins are dimmed and have an Add button that opens
/// the collection entry dialog.
class SeriesDetailPane extends ConsumerWidget {
  /// Creates the pane for the series [SeriesUrlState.name] of [state].
  const SeriesDetailPane({
    super.key,
    required this.state,
    required this.onChanged,
    this.onBack,
    this.padding = EdgeInsets.zero,
  });

  /// Current URL state; its `name` must not be `null`.
  final SeriesUrlState state;

  /// Called with the state the user asks for.
  final ValueChanged<SeriesUrlState> onChanged;

  /// Shows a Back button that calls this (single-pane layouts).
  final VoidCallback? onBack;

  /// Space around the content.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = state.name!;
    final query = (name: name, status: state.status, page: state.page);
    final coins = ref.watch(seriesCoinsProvider(query));
    final progress = ref
        .watch(allSeriesProvider)
        .value
        ?.where((s) => s.name == name)
        .firstOrNull;
    final theme = Theme.of(context);

    // A new key per series: coins of the previous series are never reused,
    // but switching Missing / Owned / All or pages keeps the grid in place.
    return RetainedAsyncBuilder<Page<CatalogCoin>>(
      key: ValueKey(name),
      value: coins,
      builder: (context, data, refreshing) => CustomScrollView(
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (onBack != null)
                        IconButton(
                          tooltip: 'Back to series',
                          icon: const Icon(Icons.arrow_back),
                          onPressed: onBack,
                        ),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      if (progress?.isComplete ?? false)
                        Padding(
                          padding: const EdgeInsets.only(left: Spacing.sm),
                          child: Icon(
                            Icons.check_circle,
                            semanticLabel: 'Series complete',
                            color: theme.colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: Spacing.md),
                    Semantics(
                      label:
                          '$name, ${progress.ownedCoins} of '
                          '${progress.totalCoins} coins owned',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: progress.totalCoins == 0
                                ? 0
                                : progress.ownedCoins / progress.totalCoins,
                          ),
                          const SizedBox(height: Spacing.xs),
                          Text(
                            progressLabel(progress),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: Spacing.lg),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<SeriesCoinStatus>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: SeriesCoinStatus.missing,
                          label: Text('Missing'),
                        ),
                        ButtonSegment(
                          value: SeriesCoinStatus.owned,
                          label: Text('Owned'),
                        ),
                        ButtonSegment(
                          value: SeriesCoinStatus.all,
                          label: Text('All'),
                        ),
                      ],
                      selected: {state.status},
                      onSelectionChanged: (s) =>
                          onChanged(state.withStatus(s.single)),
                    ),
                  ),
                  const SizedBox(height: Spacing.sm),
                  RefreshIndicatorBar(refreshing: refreshing),
                  const SizedBox(height: Spacing.sm),
                ],
              ),
            ),
          ),
          ..._content(context, ref, coins, data, query),
        ],
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<Page<CatalogCoin>> coins,
    Page<CatalogCoin>? data,
    SeriesCoinsQuery query,
  ) {
    final gridPadding = padding.copyWith(top: 0, bottom: Spacing.lg);

    if (coins.hasError && data == null) {
      final error = coins.error!;
      final notFound = error is ApiException && error.statusCode == 404;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: notFound
              ? const EmptyView(
                  message: 'Series not found',
                  icon: Icons.help_outline,
                )
              : ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(seriesCoinsProvider(query)),
                ),
        ),
      ];
    }
    if (data == null) {
      return [const SliverFillRemaining(child: LoadingView())];
    }
    if (data.items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: switch (state.status) {
            _ when data.totalItems > 0 => EmptyView(
              message: 'This page is empty',
              actionLabel: 'Go to first page',
              onAction: () => onChanged(state.withPage(1)),
            ),
            SeriesCoinStatus.missing => const EmptyView(
              message: 'You own every coin of this series',
              icon: Icons.check_circle_outline,
            ),
            SeriesCoinStatus.owned => EmptyView(
              message: "You don't own any coin of this series yet",
              icon: Icons.collections_bookmark_outlined,
              actionLabel: 'Show missing coins',
              onAction: () =>
                  onChanged(state.withStatus(SeriesCoinStatus.missing)),
            ),
            SeriesCoinStatus.all => const EmptyView(
              message: 'This series has no coins',
            ),
          },
        ),
      ];
    }
    return [
      SliverPadding(
        padding: gridPadding,
        sliver: SliverCoinGrid(
          itemCount: data.items.length,
          itemBuilder: (context, index) =>
              _SeriesCoinCard(coin: data.items[index]),
        ),
      ),
      SliverPadding(
        padding: padding.copyWith(top: 0, bottom: Spacing.xl),
        sliver: SliverToBoxAdapter(
          child: Paginator(
            page: data.page,
            totalPages: data.totalPages,
            onPageSelected: (n) => onChanged(state.withPage(n)),
          ),
        ),
      ),
    ];
  }
}

/// A coin card of the series; coins the user lacks are dimmed and can be
/// added to the collection from here.
class _SeriesCoinCard extends ConsumerWidget {
  const _SeriesCoinCard({required this.coin});

  final CatalogCoin coin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = (coin.ownedQuantity ?? 0) == 0;
    return CoinCard(
      coin: coin,
      onTap: () => context.push('/coins/${coin.id}'),
      dimmed: missing,
      detail: missing ? 'Missing' : null,
      action: missing
          ? IconButton.filledTonal(
              tooltip: 'Add ${coin.title} to collection',
              icon: const Icon(Icons.add),
              onPressed: () => _add(context),
            )
          : null,
    );
  }

  Future<void> _add(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showCollectionItemDialog(
      context,
      coin: Coin(
        id: coin.id,
        title: coin.title,
        faceValue: coin.faceValue,
        currency: coin.currency,
        coinType: coin.coinType,
        series: coin.series,
        minYear: coin.minYear,
        maxYear: coin.maxYear,
      ),
    );
    if (saved) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Added to your collection')),
      );
    }
  }
}
