import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'coin_image.dart';
import 'formatters.dart';
import 'layout_tokens.dart';

/// Height of the text area under the picture at the default text scale.
const double coinCardTextHeight = 124;

/// Catalogue tile: picture, title, years, nominal value and type.
///
/// The tile expects a height of `width + scaled coinCardTextHeight`, see
/// [SliverCoinGrid].
class CoinCard extends StatelessWidget {
  /// Creates a card for [coin] that calls [onTap] when pressed.
  const CoinCard({
    super.key,
    required this.coin,
    required this.onTap,
    this.detail,
    this.dimmed = false,
    this.action,
  });

  /// Coin to show.
  final CatalogCoin coin;

  /// Called when the card is pressed.
  final VoidCallback onTap;

  /// Line shown at the bottom instead of the coin type (e.g. what was spent).
  final String? detail;

  /// Fades the picture, e.g. for a coin the user is missing. The texts keep
  /// their full contrast.
  final bool dimmed;

  /// Button in the bottom end corner (at most 48dp square), e.g. "Add".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final owned = coin.ownedQuantity ?? 0;
    final years = formatYears(coin.minYear, coin.maxYear);
    final label =
        '${coin.title}, $years, '
        '${formatFaceValue(coin.faceValue, coin.currency)}'
        '${owned > 0 ? ', $owned owned' : ''}'
        '${detail != null ? ', $detail' : ''}';

    final content = Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Spacing.sm),
                    child: Opacity(
                      opacity: dimmed ? 0.5 : 1,
                      child: CoinImage(url: coin.obverseThumbnailUrl),
                    ),
                  ),
                  if (owned > 0)
                    Positioned(
                      top: Spacing.sm,
                      left: Spacing.sm,
                      child: _OwnedBadge(quantity: owned),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  0,
                  Spacing.md,
                  Spacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      coin.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      '$years · ${formatFaceValue(coin.faceValue, coin.currency)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            detail ?? coinTypeLabel(coin.coinType),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        // Keeps the label clear of the action button.
                        if (action != null)
                          const SizedBox(width: LayoutTokens.minTouchTarget),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          // Outside the card's own semantics, so screen readers reach it.
          if (action != null)
            PositionedDirectional(
              end: Spacing.xs,
              bottom: Spacing.xs,
              child: action!,
            ),
        ],
      ),
    );
  }
}

class _OwnedBadge extends StatelessWidget {
  const _OwnedBadge({required this.quantity});

  final int quantity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(Spacing.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.sm,
          vertical: Spacing.xs,
        ),
        child: Text(
          'Owned ×$quantity',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: scheme.onSecondaryContainer),
        ),
      ),
    );
  }
}

/// Responsive grid of [CoinCard]s inside a scroll view.
///
/// The number of columns grows with the available width (cards are at most
/// [maxCardWidth] wide); the card height follows the text scale, so large
/// system fonts do not overflow.
class SliverCoinGrid extends StatelessWidget {
  /// Creates the sliver with one tile per entry of [itemCount].
  const SliverCoinGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.maxCardWidth = 220,
  });

  /// Number of tiles.
  final int itemCount;

  /// Builds the tile at an index.
  final IndexedWidgetBuilder itemBuilder;

  /// Upper bound of a tile width in dp.
  final double maxCardWidth;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const spacing = Spacing.lg;
        final available = constraints.crossAxisExtent;
        final columns = ((available + spacing) / (maxCardWidth + spacing))
            .ceil()
            .clamp(1, 1000);
        final cardWidth = (available - spacing * (columns - 1)) / columns;
        final textHeight = MediaQuery.textScalerOf(context)
            .scale(coinCardTextHeight);
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            mainAxisExtent: cardWidth + textHeight,
          ),
          delegate: SliverChildBuilderDelegate(
            itemBuilder,
            childCount: itemCount,
          ),
        );
      },
    );
  }
}
