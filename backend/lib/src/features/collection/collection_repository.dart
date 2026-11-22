import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

import '../coins/coin_sql.dart';

/// A stored item together with the id of its owner (needed for the 403 check).
class StoredItem {
  /// Creates the pair.
  const StoredItem(this.userId, this.item);

  /// Owner of the item.
  final int userId;

  /// The item.
  final CollectionItem item;
}

/// Storage of collection entries.
///
/// Contains SQL only, no business rules.
abstract class CollectionRepository {
  /// Returns the item with [id] and its owner, or `null`.
  Future<StoredItem?> findById(int id);

  /// Returns the user's items, optionally only of one coin, newest first.
  Future<List<CollectionItem>> listItems(int userId, {int? coinId});

  /// Inserts an item for [userId]. [request] is already validated.
  Future<CollectionItem> create(int userId, CollectionItemRequest request);

  /// Overwrites the item [id] with [request] and returns the new state.
  Future<CollectionItem> update(int id, CollectionItemRequest request);

  /// Deletes the item [id].
  Future<void> delete(int id);

  /// Returns the user's coins (one entry per coin, with totals), filtered,
  /// sorted and paginated in the database.
  Future<Page<CollectionEntry>> search(int userId, CoinQuery query);

  /// Returns the summary numbers of the user's collection.
  Future<CollectionStats> stats(int userId);
}

/// PostgreSQL implementation of [CollectionRepository].
class PostgresCollectionRepository implements CollectionRepository {
  /// Creates a repository working on the given database session.
  PostgresCollectionRepository(this._session);

  final Session _session;

  static const _itemColumns =
      'id, coin_id, quantity, acquired_on, price_paid_minor, currency, notes';

  static CollectionItem _item(ResultRow row) => CollectionItem(
    id: row[0] as int,
    coinId: row[1] as int,
    quantity: row[2] as int,
    acquiredOn: row[3] as DateTime?,
    pricePaidMinor: row[4] as int?,
    currency: row[5] as String,
    notes: row[6] as String?,
  );

  static Map<String, Object?> _params(CollectionItemRequest r) => {
    'coin_id': r.coinId,
    'quantity': r.quantity,
    'acquired_on': TypedValue(Type.date, r.acquiredOn),
    'price': TypedValue(Type.bigInteger, r.pricePaidMinor),
    'notes': TypedValue(Type.text, r.notes),
  };

  @override
  Future<StoredItem?> findById(int id) async {
    final rows = await _session.execute(
      Sql.named(
        'SELECT $_itemColumns, user_id FROM collection_items WHERE id = @id',
      ),
      parameters: {'id': id},
    );
    if (rows.isEmpty) return null;
    return StoredItem(rows.first[7] as int, _item(rows.first));
  }

  @override
  Future<List<CollectionItem>> listItems(int userId, {int? coinId}) async {
    final rows = await _session.execute(
      Sql.named(
        'SELECT $_itemColumns FROM collection_items '
        'WHERE user_id = @user_id AND (@coin_id::int IS NULL OR coin_id = @coin_id) '
        'ORDER BY acquired_on DESC NULLS LAST, id DESC',
      ),
      parameters: {
        'user_id': userId,
        'coin_id': TypedValue(Type.integer, coinId),
      },
    );
    return [for (final row in rows) _item(row)];
  }

  @override
  Future<CollectionItem> create(
    int userId,
    CollectionItemRequest request,
  ) async {
    final rows = await _session.execute(
      Sql.named(
        'INSERT INTO collection_items '
        '(user_id, coin_id, quantity, acquired_on, price_paid_minor, notes) '
        'VALUES (@user_id, @coin_id, @quantity, @acquired_on, @price, @notes) '
        'RETURNING $_itemColumns',
      ),
      parameters: {'user_id': userId, ..._params(request)},
    );
    return _item(rows.first);
  }

  @override
  Future<CollectionItem> update(int id, CollectionItemRequest request) async {
    final rows = await _session.execute(
      Sql.named(
        'UPDATE collection_items SET coin_id = @coin_id, quantity = @quantity, '
        'acquired_on = @acquired_on, price_paid_minor = @price, notes = @notes, '
        'updated_at = now() WHERE id = @id RETURNING $_itemColumns',
      ),
      parameters: {'id': id, ..._params(request)},
    );
    return _item(rows.first);
  }

  @override
  Future<void> delete(int id) async {
    await _session.execute(
      Sql.named('DELETE FROM collection_items WHERE id = @id'),
      parameters: {'id': id},
    );
  }

  @override
  Future<Page<CollectionEntry>> search(int userId, CoinQuery query) async {
    final (where, params) = buildCoinWhere(query);
    final direction = query.order == SortOrder.asc ? 'ASC' : 'DESC';
    final column = sortColumns[query.sort]!;
    // Inner join: only coins the user owns. Totals come from one aggregate.
    const from = '''
      FROM coins
      JOIN (
        SELECT coin_id,
               SUM(quantity)::int AS total_quantity,
               COALESCE(SUM(price_paid_minor), 0)::bigint AS total_spent_minor,
               MIN(acquired_on) AS earliest_acquired_on
        FROM collection_items WHERE user_id = @user_id GROUP BY coin_id
      ) agg ON agg.coin_id = coins.id
    ''';
    final rows = await _session.execute(
      Sql.named('''
        SELECT $catalogColumns, total_quantity, total_spent_minor,
               earliest_acquired_on, COUNT(*) OVER() AS total_count
        $from
        $where
        ORDER BY $column $direction NULLS LAST, id ASC
        LIMIT @limit OFFSET @offset
      '''),
      parameters: {
        ...params,
        'user_id': userId,
        'limit': query.pageSize,
        'offset': query.offset,
      },
    );
    var total = rows.isEmpty
        ? 0
        : rows.first.toColumnMap()['total_count'] as int;
    if (rows.isEmpty && query.page > 1) {
      final count = await _session.execute(
        Sql.named('SELECT COUNT(*) $from $where'),
        parameters: {...params, 'user_id': userId},
      );
      total = count.first[0] as int;
    }
    return Page(
      items: [
        for (final row in rows)
          () {
            final m = row.toColumnMap();
            return CollectionEntry(
              coin: catalogCoinFromMap(m),
              totalQuantity: m['total_quantity'] as int,
              totalSpentMinor: m['total_spent_minor'] as int,
              earliestAcquiredOn: m['earliest_acquired_on'] as DateTime?,
            );
          }(),
      ],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: total,
    );
  }

  @override
  Future<CollectionStats> stats(int userId) async {
    final results = await Future.wait([
      _session.execute(
        Sql.named(
          'SELECT COUNT(DISTINCT coin_id)::int, '
          'COALESCE(SUM(quantity), 0)::int, '
          'COALESCE(SUM(price_paid_minor), 0)::bigint '
          'FROM collection_items WHERE user_id = @user_id',
        ),
        parameters: {'user_id': userId},
      ),
      // A series is complete when the user owns every coin of it.
      _session.execute(
        Sql.named('''
          SELECT COUNT(*)::int FROM (
            SELECT c.series
            FROM coins c
            LEFT JOIN (
              SELECT DISTINCT coin_id FROM collection_items WHERE user_id = @user_id
            ) o ON o.coin_id = c.id
            WHERE c.series IS NOT NULL
            GROUP BY c.series
            HAVING COUNT(*) = COUNT(o.coin_id)
          ) complete
        '''),
        parameters: {'user_id': userId},
      ),
    ]);
    final totals = results[0].first;
    return CollectionStats(
      uniqueCoins: totals[0] as int,
      totalQuantity: totals[1] as int,
      totalSpentMinor: totals[2] as int,
      completedSeries: results[1].first[0] as int,
    );
  }
}
