import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/auth/session_controller.dart';
import '../../catalog/ui/catalog_view_model.dart';
import '../../coin_detail/ui/coin_detail_view_model.dart';
import '../../series/ui/series_view_model.dart';
import '../data/collection_repository.dart';

/// One page of the user's collection for a [CoinQuery].
///
/// The query lives in the page URL, like in the catalogue. Watches the
/// session, so the data disappears on sign-out.
final collectionPageProvider = FutureProvider.autoDispose
    .family<Page<CollectionEntry>, CoinQuery>((ref, query) {
      ref.watch(sessionProvider);
      return ref.watch(collectionRepositoryProvider).entries(query);
    });

/// Totals of the user's collection.
final collectionStatsProvider = FutureProvider.autoDispose<CollectionStats>((
  ref,
) {
  ref.watch(sessionProvider);
  return ref.watch(collectionRepositoryProvider).stats();
});

/// Changes the collection and refreshes every view that shows it.
///
/// After each successful change the coin details, the catalogue (owned
/// badges), the collection list and its totals are reloaded in place; no page
/// reload is needed.
final collectionActionsProvider = Provider<CollectionActions>(
  CollectionActions.new,
);

/// Add, change and remove collection entries.
class CollectionActions {
  /// Creates the actions on top of [_ref].
  CollectionActions(this._ref);

  final Ref _ref;

  CollectionRepository get _repository =>
      _ref.read(collectionRepositoryProvider);

  /// Adds an entry and refreshes dependent views.
  Future<CollectionItem> add(CollectionItemRequest request) async {
    final item = await _repository.add(request);
    refreshViews();
    return item;
  }

  /// Replaces entry [id] and refreshes dependent views.
  Future<CollectionItem> update(int id, CollectionItemRequest request) async {
    final item = await _repository.update(id, request);
    refreshViews();
    return item;
  }

  /// Deletes entry [id] and refreshes dependent views.
  Future<void> delete(int id) async {
    await _repository.delete(id);
    refreshViews();
  }

  /// Reloads everything that depends on the collection.
  void refreshViews() {
    _ref
      ..invalidate(coinDetailProvider)
      ..invalidate(catalogPageProvider)
      ..invalidate(collectionPageProvider)
      ..invalidate(collectionStatsProvider)
      ..invalidate(seriesListProvider)
      ..invalidate(allSeriesProvider)
      ..invalidate(seriesCoinsProvider);
  }
}
