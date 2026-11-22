import 'package:backend/src/features/coins/coin_sql.dart';
import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('buildCoinWhere', () {
    test('an empty query has no WHERE clause and no parameters', () {
      final (where, params) = buildCoinWhere(const CoinQuery());
      expect(where, isEmpty);
      expect(params, isEmpty);
    });

    test('user text goes only into parameters, never into the SQL', () {
      const evil = "x'; DROP TABLE coins; --";
      final (where, params) = buildCoinWhere(
        const CoinQuery(
          q: evil,
          series: evil,
          composition: evil,
          minYear: 1990,
          maxYear: 2000,
        ),
      );
      expect(where, startsWith('WHERE '));
      expect(where, isNot(contains('DROP')));
      expect(where, isNot(contains(evil)));
      expect(params['series'], evil);
      expect(params['composition'], evil);
      expect(params.keys, containsAll(['q', 'series', 'composition']));
      // Every placeholder used in the SQL has a matching parameter.
      final placeholders = RegExp(r'@(\w+)').allMatches(where).map((m) => m[1]);
      expect(params.keys, containsAll(placeholders.toSet()));
    });

    test('LIKE wildcards in the search text are matched literally', () {
      final (_, params) = buildCoinWhere(const CoinQuery(q: r'100%_a\b'));
      // The backslash is escaped too, so it cannot escape the next character.
      expect(params['q'], r'%100\%\_a\\b%');
    });

    test('conditions are joined with AND', () {
      final (where, _) = buildCoinWhere(
        const CoinQuery(type: CoinType.collector, minYear: 2000),
      );
      expect(where, contains(' AND '));
      expect(where, contains('coin_type = @type'));
    });
  });

  test('every sort field maps to a column, so none can reach SQL raw', () {
    for (final field in CoinSortField.values) {
      expect(sortColumns[field], isNotNull, reason: '$field');
      expect(sortColumns[field], matches(RegExp(r'^[a-z_]+$')));
    }
  });
}
