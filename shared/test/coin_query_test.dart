import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('CoinQuery.fromQueryParameters', () {
    test('uses defaults for an empty query', () {
      final q = CoinQuery.fromQueryParameters({});
      expect(q.sort, CoinSortField.title);
      expect(q.order, SortOrder.asc);
      expect(q.page, 1);
      expect(q.pageSize, CoinQuery.defaultPageSize);
      expect(q.offset, 0);
      expect(q.q, isNull);
    });

    test('parses every parameter', () {
      final q = CoinQuery.fromQueryParameters({
        'q': ' king ',
        'type': 'collector',
        'series': 'Kings',
        'composition': 'Silver',
        'faceValue': '10.5',
        'minYear': '1995',
        'maxYear': '2000',
        'sort': 'faceValue',
        'order': 'desc',
        'page': '3',
        'pageSize': '10',
      });
      expect(q.q, 'king');
      expect(q.type, CoinType.collector);
      expect(q.faceValue, 10.5);
      expect(q.minYear, 1995);
      expect(q.sort, CoinSortField.faceValue);
      expect(q.order, SortOrder.desc);
      expect(q.offset, 20);
    });

    test('treats blank values as missing', () {
      final q = CoinQuery.fromQueryParameters({'q': '  ', 'type': ''});
      expect(q.q, isNull);
      expect(q.type, isNull);
    });

    test('collects all errors in one exception', () {
      expect(
        () => CoinQuery.fromQueryParameters({
          'type': 'x',
          'sort': 'x',
          'order': 'up',
          'page': '0',
          'pageSize': '101',
          'minYear': 'abc',
          'faceValue': 'NaN',
          'q': 'a' * 101,
        }),
        throwsA(
          isA<CoinQueryException>().having(
            (e) => e.fieldErrors.keys,
            'keys',
            containsAll([
              'type',
              'sort',
              'order',
              'page',
              'pageSize',
              'minYear',
              'faceValue',
              'q',
            ]),
          ),
        ),
      );
    });

    test('rejects minYear greater than maxYear', () {
      expect(
        () => CoinQuery.fromQueryParameters({
          'minYear': '2000',
          'maxYear': '1990',
        }),
        throwsA(isA<CoinQueryException>()),
      );
    });

    test('round-trips through toQueryParameters', () {
      const original = CoinQuery(
        q: 'x',
        type: CoinType.standard,
        minYear: 1990,
        sort: CoinSortField.year,
        order: SortOrder.desc,
        page: 2,
      );
      final parsed = CoinQuery.fromQueryParameters(
        original.toQueryParameters(),
      );
      expect(parsed.q, 'x');
      expect(parsed.type, CoinType.standard);
      expect(parsed.minYear, 1990);
      expect(parsed.sort, CoinSortField.year);
      expect(parsed.order, SortOrder.desc);
      expect(parsed.page, 2);
      expect(parsed.toQueryParameters(), original.toQueryParameters());
      expect(parsed, original);
    });
  });

  group('CoinQuery equality', () {
    test('equal queries have equal hash codes', () {
      const a = CoinQuery(q: 'x', minYear: 2000, page: 2);
      const b = CoinQuery(q: 'x', minYear: 2000, page: 2);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('any differing parameter makes queries unequal', () {
      const base = CoinQuery(q: 'x');
      expect(base == const CoinQuery(q: 'y'), isFalse);
      expect(base == base.copyWith(page: 2), isFalse);
      expect(base == const CoinQuery(q: 'x', order: SortOrder.desc), isFalse);
      expect(base == const CoinQuery(q: 'x', faceValue: 2), isFalse);
    });
  });

  group('Page', () {
    test('computes totalPages and round-trips JSON', () {
      const page = Page<int>(
        items: [1, 2],
        page: 1,
        pageSize: 2,
        totalItems: 5,
      );
      expect(page.totalPages, 3);
      final json = page.toJson((i) => {'v': i});
      expect(json['totalPages'], 3);
      final back = Page.fromJson(json, (m) => m['v'] as int);
      expect(back.items, [1, 2]);
      expect(back.totalItems, 5);
    });

    test('has zero pages when empty', () {
      const page = Page<int>(items: [], page: 1, pageSize: 24, totalItems: 0);
      expect(page.totalPages, 0);
    });
  });

  test('ApiError round-trips JSON', () {
    const error = ApiError('Bad', fieldErrors: {'email': 'Invalid'});
    final back = ApiError.fromJson(error.toJson());
    expect(back.message, 'Bad');
    expect(back.fieldErrors, {'email': 'Invalid'});
  });
}
