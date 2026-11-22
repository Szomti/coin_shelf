import 'package:coin_shelf/src/core/ui/coin_query_url.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared/shared.dart';

void main() {
  group('coinQueryLocation', () {
    test('omits defaults', () {
      expect(coinQueryLocation('/', const CoinQuery()), '/');
      expect(
        coinQueryLocation('/', const CoinQuery(q: 'silver', page: 3)),
        '/?q=silver&page=3',
      );
      expect(
        coinQueryLocation(
          '/',
          const CoinQuery(sort: CoinSortField.year, order: SortOrder.desc),
        ),
        '/?sort=year&order=desc',
      );
    });

    test('encodes special characters and round-trips', () {
      const query = CoinQuery(
        q: 'a&b c',
        series: 'Kings/Princes',
        minYear: 1999,
      );
      final uri = Uri.parse(coinQueryLocation('/', query));
      expect(uri.queryParameters['q'], 'a&b c');
      expect(parseCoinQuery(uri.queryParameters), query);
    });
  });

  group('parseCoinQuery', () {
    test('falls back to the default query for invalid input', () {
      expect(parseCoinQuery({'page': 'x'}), const CoinQuery());
      expect(parseCoinQuery({'sort': 'acquiredOn'}), const CoinQuery());
    });

    test('allows collection sorts only for collections', () {
      expect(
        parseCoinQuery({'sort': 'quantity'}, collection: true).sort,
        CoinSortField.quantity,
      );
    });
  });

  group('CoinQueryEditing', () {
    const base = CoinQuery(q: 'x', type: CoinType.collector, page: 4);

    test('change keeps omitted fields and clears with null', () {
      final next = base.change(series: 'S');
      expect(next.q, 'x');
      expect(next.type, CoinType.collector);
      expect(next.series, 'S');
      expect(base.change(type: null).type, isNull);
      expect(base.change(q: null).q, isNull);
    });

    test('changing results resets the page, changing the page does not', () {
      expect(base.change(series: 'S').page, 1);
      expect(base.change(sort: CoinSortField.year).page, 1);
      expect(base.change(page: 6).page, 6);
      expect(base.change().page, 4);
    });

    test('cleared drops search and filters but keeps sorting', () {
      const sorted = CoinQuery(
        q: 'x',
        minYear: 2000,
        sort: CoinSortField.weight,
        order: SortOrder.desc,
        page: 2,
      );
      final cleared = sorted.cleared();
      expect(cleared.q, isNull);
      expect(cleared.minYear, isNull);
      expect(cleared.sort, CoinSortField.weight);
      expect(cleared.order, SortOrder.desc);
      expect(cleared.page, 1);
    });

    test('counts active filters; the year range counts once', () {
      expect(const CoinQuery(q: 'only search').activeFilterCount, 0);
      expect(const CoinQuery(q: 'only search').hasFilters, isFalse);
      expect(
        const CoinQuery(
          type: CoinType.standard,
          series: 'S',
          minYear: 1,
          maxYear: 2,
        ).activeFilterCount,
        3,
      );
    });
  });
}
