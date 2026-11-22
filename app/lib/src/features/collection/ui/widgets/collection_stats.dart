import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../../core/ui/formatters.dart';
import '../../../../core/ui/layout_tokens.dart';

/// Totals of the collection as a row of small cards.
///
/// From expanded windows up the cards share one row; on narrower windows the
/// row scrolls horizontally. While loading it shows empty cards, and it is
/// hidden when the totals cannot be loaded (the list below reports errors).
class CollectionStatsHeader extends StatelessWidget {
  /// Creates the header for [stats].
  const CollectionStatsHeader({super.key, required this.stats});

  /// Totals, as loaded.
  final AsyncValue<CollectionStats> stats;

  @override
  Widget build(BuildContext context) {
    final value = stats.value;
    if (stats.hasError && value == null) return const SizedBox.shrink();

    final tiles = [
      _Tile('Coins', value == null ? null : formatNumber(value.uniqueCoins)),
      _Tile('Pieces', value == null ? null : formatNumber(value.totalQuantity)),
      _Tile(
        'Spent',
        value == null ? null : formatMinorUnits(value.totalSpentMinor, 'PLN'),
      ),
      _Tile(
        'Series completed',
        value == null ? null : formatNumber(value.completedSeries),
      ),
    ];

    if (context.widthClass.isAtLeast(WindowWidthClass.expanded)) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: Spacing.md),
              Expanded(child: tiles[i]),
            ],
          ],
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: Spacing.md),
              SizedBox(width: 150, child: tiles[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: ${value ?? 'loading'}',
      excludeSemantics: true,
      child: Card.filled(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Spacing.xs),
              Text(value ?? '–', style: theme.textTheme.titleLarge),
            ],
          ),
        ),
      ),
    );
  }
}
