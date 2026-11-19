import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

/// Data access for the `coins` table. All queries are parameterized.
class CoinRepository {
  /// Creates a repository working on [session] (a connection, pool or
  /// transaction).
  CoinRepository(this._session);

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
