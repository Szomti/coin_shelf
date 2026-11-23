import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/auth/session_controller.dart';
import '../data/series_repository.dart';

/// Parameters of the series list.
typedef SeriesListQuery = ({String? q, SeriesSort sort, SeriesScope scope});

/// Parameters of the coins of one series.
typedef SeriesCoinsQuery = ({String name, SeriesCoinStatus status, int page});

/// The series list for a [SeriesListQuery]. Watches the session.
final seriesListProvider = FutureProvider.autoDispose
    .family<List<SeriesProgress>, SeriesListQuery>((ref, query) {
      ref.watch(sessionProvider);
      return ref
          .watch(seriesRepositoryProvider)
          .list(q: query.q, sort: query.sort, scope: query.scope);
    });

/// Every series with the user's progress, by name.
///
/// The detail header reads the progress of the open series from here, so it
/// works for a deep link and for a series the list does not show.
final allSeriesProvider = FutureProvider.autoDispose<List<SeriesProgress>>((
  ref,
) {
  ref.watch(sessionProvider);
  return ref
      .watch(seriesRepositoryProvider)
      .list(sort: SeriesSort.name, scope: SeriesScope.all);
});

/// One page of coins of a series. Watches the session.
final seriesCoinsProvider = FutureProvider.autoDispose
    .family<Page<CatalogCoin>, SeriesCoinsQuery>((ref, query) {
      ref.watch(sessionProvider);
      return ref
          .watch(seriesRepositoryProvider)
          .coins(name: query.name, status: query.status, page: query.page);
    });
