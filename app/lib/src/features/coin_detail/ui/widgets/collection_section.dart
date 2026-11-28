import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/auth/session_controller.dart';
import '../../../../core/ui/async_states.dart';
import '../../../../core/ui/formatters.dart';
import '../../../../core/ui/layout_tokens.dart';
import '../../../collection/ui/collection_view_model.dart';
import '../../../collection/ui/widgets/collection_item_dialog.dart';

/// "In my collection" block of the coin detail screen.
///
/// Guests see an invitation to sign in. Signed-in users see their entries of
/// this coin with the totals, and can add, edit and remove entries; every
/// change refreshes the views that show the collection.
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
    final quantity = items.fold<int>(0, (sum, i) => sum + i.quantity);
    final spent = items.fold<int>(0, (sum, i) => sum + (i.pricePaidMinor ?? 0));
    final summary = StringBuffer(
      items.isEmpty ? "You don't own this coin yet" : 'You own $quantity',
    );
    if (items.any((i) => i.pricePaidMinor != null)) {
      summary.write(
        ' · spent ${formatMinorUnits(spent, items.first.currency)}',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(summary.toString(), style: theme.textTheme.titleSmall),
        for (final item in items)
          // Right click (or a two-finger tap on a trackpad) opens the same
          // actions as the two buttons.
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onSecondaryTapUp: (details) =>
                _showMenu(context, ref, item, details.globalPosition),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_title(item)),
              subtitle: item.notes == null ? null : Text(item.notes!),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit entry',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, ref, item),
                  ),
                  IconButton(
                    tooltip: 'Delete entry',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, item),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: Spacing.sm),
        FilledButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add to collection'),
        ),
      ],
    );
  }

  Future<void> _showMenu(
    BuildContext context,
    WidgetRef ref,
    CollectionItem item,
    Offset position,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(value: 'edit', child: Text('Edit')),
        PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'edit':
        await _edit(context, ref, item);
      case 'delete':
        await _delete(context, ref, item);
    }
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

  Future<void> _add(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showCollectionItemDialog(context, coin: detail.coin);
    if (saved) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Added to your collection')),
      );
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    CollectionItem item,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showCollectionItemDialog(
      context,
      coin: detail.coin,
      item: item,
    );
    if (saved) {
      messenger.showSnackBar(const SnackBar(content: Text('Entry updated')));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CollectionItem item,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(collectionActionsProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(_title(item)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await actions.delete(item.id);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Entry deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await actions.add(
                CollectionItemRequest(
                  coinId: item.coinId,
                  quantity: item.quantity,
                  acquiredOn: item.acquiredOn,
                  pricePaidMinor: item.pricePaidMinor,
                  notes: item.notes,
                ),
              );
              messenger.showSnackBar(
                const SnackBar(content: Text('Entry restored')),
              );
            } on ApiException catch (e) {
              messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
            }
          },
        ),
      ),
    );
  }
}
