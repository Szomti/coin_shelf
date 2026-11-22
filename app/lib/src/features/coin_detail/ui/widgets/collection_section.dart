import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../../core/auth/session_controller.dart';
import '../../../../core/ui/formatters.dart';
import '../../../../core/ui/layout_tokens.dart';

/// "In my collection" block of the coin detail screen.
///
/// Guests see an invitation to sign in; signed-in users see their entries of
/// this coin with the totals.
class CollectionSection extends ConsumerWidget {
  /// Creates the section for [detail].
  const CollectionSection({super.key, required this.detail});

  /// Coin whose entries are shown.
  final CoinDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(sessionProvider) != null;
    final theme = Theme.of(context);

    if (!signedIn) {
      return Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sign in to track this coin'),
              const SizedBox(height: Spacing.md),
              FilledButton(
                onPressed: () => context.go(
                  Uri(
                    path: '/login',
                    queryParameters: {'from': '/coins/${detail.coin.id}'},
                  ).toString(),
                ),
                child: const Text('Sign in'),
              ),
            ],
          ),
        ),
      );
    }

    final items = detail.myItems ?? const <CollectionItem>[];
    if (items.isEmpty) {
      return const Text("You don't own this coin yet");
    }
    final quantity = items.fold<int>(0, (sum, i) => sum + i.quantity);
    final spent = items.fold<int>(0, (sum, i) => sum + (i.pricePaidMinor ?? 0));
    final currency = items.first.currency;
    final summary = StringBuffer('You own $quantity');
    if (items.any((i) => i.pricePaidMinor != null)) {
      summary.write(' · spent ${formatMinorUnits(spent, currency)}');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(summary.toString(), style: theme.textTheme.titleSmall),
        for (final item in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_title(item)),
            subtitle: item.notes == null ? null : Text(item.notes!),
          ),
      ],
    );
  }

  static String _title(CollectionItem item) {
    final parts = [
      '×${item.quantity}',
      if (item.acquiredOn != null) formatDay(item.acquiredOn!),
      if (item.pricePaidMinor != null)
        formatMinorUnits(item.pricePaidMinor!, item.currency),
    ];
    return parts.join(' · ');
  }
}
