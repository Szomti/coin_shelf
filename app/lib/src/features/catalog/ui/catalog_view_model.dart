import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/auth/session_controller.dart';
import '../data/catalog_repository.dart';

/// One page of the catalogue for a [CoinQuery].
///
/// The query itself lives in the page URL (so it survives a refresh and can be
/// shared), and this provider turns it into data. It watches the session, so
/// `ownedQuantity` appears and disappears on sign-in and sign-out. Invalidate
/// it after a collection change to refresh the owned badges.
final catalogPageProvider = FutureProvider.autoDispose
    .family<Page<CatalogCoin>, CoinQuery>((ref, query) {
      ref.watch(sessionProvider);
      return ref.watch(catalogRepositoryProvider).coins(query);
    });

/// Values for the filter controls; loaded once per session of the app.
final catalogFiltersProvider = FutureProvider<CatalogFilters>(
  (ref) => ref.watch(catalogRepositoryProvider).filters(),
);
