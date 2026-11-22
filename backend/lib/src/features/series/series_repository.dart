import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

import '../coins/coin_sql.dart';

/// Reads series progress.
///
/// Contains SQL only, no business rules.
abstract class SeriesRepository {
  /// Returns the progress of every series (see [scope]), optionally filtered
  /// by the text [q], ordered by [sort].
  Future<List<SeriesProgress>> progress(
    int userId, {
    String? q,
    required SeriesSort sort,
    required SeriesScope scope,
  });

  /// Whether the catalogue has any coin in the series [name].
  Future<bool> exists(String name);

  /// Returns a page of the coins of series [name] filtered by [status];
  /// every coin carries `ownedQuantity`.
  Future<Page<CatalogCoin>> coins(
    int userId, {
    required String name,
    required SeriesCoinStatus status,
    required int page,
    required int pageSize,
  });
}

/// PostgreSQL implementation of [SeriesRepository].
class PostgresSeriesRepository implements SeriesRepository {
  /// Creates a repository working on the given database session.
  PostgresSeriesRepository(this._session);

  final Session _session;

  /// Per-coin aggregate of the user's pieces (one row per owned coin).
  static const _ownedJoin = '''
    LEFT JOIN (
      SELECT coin_id, SUM(quantity)::int AS owned_quantity
      FROM collection_items WHERE user_id = @user_id GROUP BY coin_id
    ) o ON o.coin_id = coins.id
  ''';

  @override
  Future<List<SeriesProgress>> progress(
    int userId, {
    String? q,
    required SeriesSort sort,
    required SeriesScope scope,
  }) async {
    // Both counts come from one pass over the coins (no query per series).
    // The ORDER BY text is chosen from fixed strings, never from the request.
    final order = switch (sort) {
      SeriesSort.progress =>
        'COUNT(o.owned_quantity)::float8 / COUNT(*) DESC, series ASC',
      SeriesSort.name => 'series ASC',
    };
    final having = scope == SeriesScope.owned
        ? 'HAVING COUNT(o.owned_quantity) > 0'
        : '';
    final rows = await _session.execute(
      Sql.named('''
        SELECT series, COUNT(*)::int AS total,
               COUNT(*) FILTER (WHERE o.owned_quantity IS NOT NULL)::int AS owned
        FROM coins
        $_ownedJoin
        WHERE series IS NOT NULL AND (@q::text IS NULL OR series ILIKE @q)
        GROUP BY series
        $having
        ORDER BY $order
      '''),
      parameters: {
        'user_id': userId,
        'q': TypedValue(Type.text, q == null ? null : '%${escapeLike(q)}%'),
      },
    );
    return [
      for (final row in rows)
        SeriesProgress(
          name: row[0] as String,
          totalCoins: row[1] as int,
          ownedCoins: row[2] as int,
        ),
    ];
  }

  @override
  Future<bool> exists(String name) async {
    final rows = await _session.execute(
      Sql.named('SELECT 1 FROM coins WHERE series = @name LIMIT 1'),
      parameters: {'name': name},
    );
    return rows.isNotEmpty;
  }

  @override
  Future<Page<CatalogCoin>> coins(
    int userId, {
    required String name,
    required SeriesCoinStatus status,
    required int page,
    required int pageSize,
  }) async {
    final statusCondition = switch (status) {
      SeriesCoinStatus.missing => 'AND o.owned_quantity IS NULL',
      SeriesCoinStatus.owned => 'AND o.owned_quantity IS NOT NULL',
      SeriesCoinStatus.all => '',
    };
    final from = 'FROM coins $_ownedJoin WHERE series = @name $statusCondition';
    final params = {'user_id': userId, 'name': name};
    final rows = await _session.execute(
      Sql.named('''
        SELECT $catalogColumns, o.owned_quantity,
               COUNT(*) OVER() AS total_count
        $from
        ORDER BY min_year ASC, title ASC, id ASC
        LIMIT @limit OFFSET @offset
      '''),
      parameters: {
        ...params,
        'limit': pageSize,
        'offset': (page - 1) * pageSize,
      },
    );
    var total = rows.isEmpty
        ? 0
        : rows.first.toColumnMap()['total_count'] as int;
    if (rows.isEmpty && page > 1) {
      final count = await _session.execute(
        Sql.named('SELECT COUNT(*) $from'),
        parameters: params,
      );
      total = count.first[0] as int;
    }
    return Page(
      items: [
        for (final row in rows)
          // A coin without a row in the aggregate is owned 0 times.
          catalogCoinFromMap({
            ...row.toColumnMap(),
            'owned_quantity': row.toColumnMap()['owned_quantity'] ?? 0,
          }),
      ],
      page: page,
      pageSize: pageSize,
      totalItems: total,
    );
  }
}
