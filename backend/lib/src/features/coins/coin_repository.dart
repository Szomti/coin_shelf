import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

/// Read access to the coin catalogue.
abstract class CoinRepository {
  /// Returns the page of coins matching [query] (filtered, sorted and
  /// paginated in the database).
  Future<Page<CatalogCoin>> search(CoinQuery query);

  /// Returns the values available for filtering.
  Future<CatalogFilters> filters();

  /// Returns the coin with [id] or `null` when there is none.
  Future<Coin?> findById(int id);
}

/// PostgreSQL implementation of [CoinRepository]. All queries are
/// parameterized; only whitelisted column names are interpolated.
class PostgresCoinRepository implements CoinRepository {
  /// Creates a repository working on [session] (a connection, pool or
  /// transaction).
  PostgresCoinRepository(this._session);

  final Session _session;

  static final _upsertSql = Sql.named('''
    INSERT INTO coins (
      numista_id, title, face_value, currency, coin_type, series,
      min_year, max_year,
      composition, weight_g, diameter_mm, thickness_mm,
      obverse_description, reverse_description,
      obverse_image_url, reverse_image_url,
      obverse_thumbnail_url, reverse_thumbnail_url, image_credit, numista_url
    ) VALUES (
      @numista_id, @title, @face_value, @currency, @coin_type, @series,
      @min_year, @max_year,
      @composition, @weight_g, @diameter_mm, @thickness_mm,
      @obverse_description, @reverse_description,
      @obverse_image_url, @reverse_image_url,
      @obverse_thumbnail_url, @reverse_thumbnail_url, @image_credit, @numista_url
    )
    ON CONFLICT (numista_id) DO UPDATE SET
      title               = EXCLUDED.title,
      face_value          = EXCLUDED.face_value,
      currency            = EXCLUDED.currency,
      coin_type           = EXCLUDED.coin_type,
      series              = EXCLUDED.series,
      min_year            = EXCLUDED.min_year,
      max_year            = EXCLUDED.max_year,
      composition         = EXCLUDED.composition,
      weight_g            = EXCLUDED.weight_g,
      diameter_mm         = EXCLUDED.diameter_mm,
      thickness_mm        = EXCLUDED.thickness_mm,
      obverse_description = EXCLUDED.obverse_description,
      reverse_description = EXCLUDED.reverse_description,
      obverse_image_url   = EXCLUDED.obverse_image_url,
      reverse_image_url   = EXCLUDED.reverse_image_url,
      obverse_thumbnail_url = EXCLUDED.obverse_thumbnail_url,
      reverse_thumbnail_url = EXCLUDED.reverse_thumbnail_url,
      image_credit        = EXCLUDED.image_credit,
      numista_url         = EXCLUDED.numista_url,
      updated_at          = now()
    RETURNING (xmax = 0) AS inserted
  ''');

  /// Column to sort by; the only dynamic part of the search SQL.
  static const _sortColumns = {
    CoinSortField.title: 'title',
    CoinSortField.year: 'min_year',
    CoinSortField.faceValue: 'face_value',
    CoinSortField.weight: 'weight_g',
    CoinSortField.diameter: 'diameter_mm',
  };

  static const _selectColumns = '''
    id, numista_id, title, face_value::float8 AS face_value, currency,
    coin_type, series, min_year, max_year, composition, weight_g, diameter_mm,
    thickness_mm, obverse_description, reverse_description,
    obverse_image_url, reverse_image_url, obverse_thumbnail_url,
    reverse_thumbnail_url, image_credit, numista_url
  ''';

  /// Builds the WHERE clause (fixed fragments, values as parameters).
  static (String, Map<String, Object?>) _where(CoinQuery query) {
    final conditions = <String>[];
    final params = <String, Object?>{};
    if (query.q != null) {
      conditions.add('(title ILIKE @q OR series ILIKE @q)');
      params['q'] = '%${_escapeLike(query.q!)}%';
    }
    if (query.type != null) {
      conditions.add('coin_type = @type');
      params['type'] = query.type!.value;
    }
    if (query.series != null) {
      conditions.add('series = @series');
      params['series'] = query.series;
    }
    if (query.composition != null) {
      conditions.add('composition = @composition');
      params['composition'] = query.composition;
    }
    if (query.faceValue != null) {
      conditions.add('face_value = @face_value');
      params['face_value'] = TypedValue(
        Type.numeric,
        query.faceValue.toString(),
      );
    }
    // A coin matches a year range when its minting years overlap it.
    if (query.minYear != null) {
      conditions.add('COALESCE(max_year, min_year) >= @min_year');
      params['min_year'] = query.minYear;
    }
    if (query.maxYear != null) {
      conditions.add('min_year <= @max_year');
      params['max_year'] = query.maxYear;
    }
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    return (where, params);
  }

  /// Escapes the LIKE wildcards (percent, underscore) and the backslash
  /// escape character, so user text is matched literally by ILIKE.
  static String _escapeLike(String text) =>
      text.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');

  @override
  Future<Page<CatalogCoin>> search(CoinQuery query) async {
    final (where, params) = _where(query);
    final direction = query.order == SortOrder.asc ? 'ASC' : 'DESC';
    final column = _sortColumns[query.sort]!;
    final rows = await _session.execute(
      Sql.named('''
        SELECT $_selectColumns, COUNT(*) OVER() AS total_count
        FROM coins
        $where
        ORDER BY $column $direction NULLS LAST, id ASC
        LIMIT @limit OFFSET @offset
      '''),
      parameters: {...params, 'limit': query.pageSize, 'offset': query.offset},
    );
    var total = rows.isEmpty
        ? 0
        : rows.first.toColumnMap()['total_count'] as int;
    if (rows.isEmpty && query.page > 1) {
      // Page out of range: the window count is lost, so count separately.
      final count = await _session.execute(
        Sql.named('SELECT COUNT(*) FROM coins $where'),
        parameters: params,
      );
      total = count.first[0] as int;
    }
    return Page(
      items: [
        for (final row in rows)
          CatalogCoin.fromCoin(_coinFromMap(row.toColumnMap())),
      ],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: total,
    );
  }

  @override
  Future<CatalogFilters> filters() async {
    final results = await Future.wait([
      _session.execute('SELECT DISTINCT coin_type FROM coins ORDER BY 1'),
      _session.execute(
        'SELECT DISTINCT series FROM coins WHERE series IS NOT NULL ORDER BY 1',
      ),
      _session.execute(
        'SELECT DISTINCT composition FROM coins '
        'WHERE composition IS NOT NULL ORDER BY 1',
      ),
      _session.execute(
        'SELECT DISTINCT face_value::float8 FROM coins ORDER BY 1',
      ),
      _session.execute(
        'SELECT MIN(min_year), MAX(COALESCE(max_year, min_year)) FROM coins',
      ),
    ]);
    final years = results[4].first;
    return CatalogFilters(
      types: [for (final r in results[0]) CoinType.fromValue(r[0] as String)],
      series: [for (final r in results[1]) r[0] as String],
      compositions: [for (final r in results[2]) r[0] as String],
      faceValues: [for (final r in results[3]) r[0] as double],
      minYear: years[0] as int?,
      maxYear: years[1] as int?,
    );
  }

  @override
  Future<Coin?> findById(int id) async {
    final rows = await _session.execute(
      Sql.named('SELECT $_selectColumns FROM coins WHERE id = @id'),
      parameters: {'id': id},
    );
    return rows.isEmpty ? null : _coinFromMap(rows.first.toColumnMap());
  }

  static Coin _coinFromMap(Map<String, Object?> m) => Coin(
    id: m['id'] as int,
    numistaId: m['numista_id'] as int?,
    title: m['title'] as String,
    faceValue: m['face_value'] as double,
    currency: m['currency'] as String,
    coinType: CoinType.fromValue(m['coin_type'] as String),
    series: m['series'] as String?,
    minYear: m['min_year'] as int,
    maxYear: m['max_year'] as int?,
    composition: m['composition'] as String?,
    weightGrams: m['weight_g'] as double?,
    diameterMm: m['diameter_mm'] as double?,
    thicknessMm: m['thickness_mm'] as double?,
    obverseDescription: m['obverse_description'] as String?,
    reverseDescription: m['reverse_description'] as String?,
    obverseImageUrl: m['obverse_image_url'] as String?,
    reverseImageUrl: m['reverse_image_url'] as String?,
    obverseThumbnailUrl: m['obverse_thumbnail_url'] as String?,
    reverseThumbnailUrl: m['reverse_thumbnail_url'] as String?,
    imageCredit: m['image_credit'] as String?,
    numistaUrl: m['numista_url'] as String?,
  );

  /// Inserts [coin] or updates the row with the same `numista_id`.
  ///
  /// Returns `true` when a new row was created, `false` when updated.
  Future<bool> upsertByNumistaId(Coin coin) async {
    if (coin.numistaId == null) {
      throw ArgumentError.value(coin, 'coin', 'numistaId is required');
    }
    final result = await _session.execute(
      _upsertSql,
      parameters: {
        'numista_id': coin.numistaId,
        'title': coin.title,
        'face_value': TypedValue(Type.numeric, coin.faceValue.toString()),
        'currency': coin.currency,
        'coin_type': coin.coinType.value,
        'series': TypedValue(Type.text, coin.series),
        'min_year': coin.minYear,
        'max_year': TypedValue(Type.integer, coin.maxYear),
        'composition': TypedValue(Type.text, coin.composition),
        'weight_g': TypedValue(Type.double, coin.weightGrams),
        'diameter_mm': TypedValue(Type.double, coin.diameterMm),
        'thickness_mm': TypedValue(Type.double, coin.thicknessMm),
        'obverse_description': TypedValue(Type.text, coin.obverseDescription),
        'reverse_description': TypedValue(Type.text, coin.reverseDescription),
        'obverse_image_url': TypedValue(Type.text, coin.obverseImageUrl),
        'reverse_image_url': TypedValue(Type.text, coin.reverseImageUrl),
        'obverse_thumbnail_url': TypedValue(
          Type.text,
          coin.obverseThumbnailUrl,
        ),
        'reverse_thumbnail_url': TypedValue(
          Type.text,
          coin.reverseThumbnailUrl,
        ),
        'image_credit': TypedValue(Type.text, coin.imageCredit),
        'numista_url': TypedValue(Type.text, coin.numistaUrl),
      },
    );
    return result.first[0] as bool;
  }
}
