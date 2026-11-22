import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/auth/session_controller.dart';
import '../../catalog/data/catalog_repository.dart';

/// Details of the coin with the given id.
///
/// Watches the session, so the "In my collection" entries appear after signing
/// in. Invalidate it after changing the collection.
final coinDetailProvider = FutureProvider.autoDispose.family<CoinDetail, int>((
  ref,
  id,
) {
  ref.watch(sessionProvider);
  return ref.watch(catalogRepositoryProvider).coin(id);
});
