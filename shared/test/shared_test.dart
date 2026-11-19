import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('Coin JSON', () {
    test('round-trips through toJson / fromJson', () {
      const coin = Coin(
        id: 1,
        numistaId: 123,
        title: '2 Złote (Year 2000)',
        faceValue: 2,
        coinType: CoinType.circulatingCommemorative,
        series: 'Polish Kings and Princes',
        minYear: 2000,
        maxYear: 2000,
        composition: 'Nordic gold',
        weightGrams: 8.15,
        diameterMm: 27,
        obverseThumbnailUrl: 'https://example.com/o-180.jpg',
        imageCredit: 'Narodowy Bank Polski',
      );

      final parsed = Coin.fromJson(coin.toJson());

      expect(parsed.toJson(), coin.toJson());
    });

    test('accepts integers for double fields', () {
      final coin = Coin.fromJson({
        'title': '2 Złote',
        'faceValue': 2,
        'minYear': 1995,
        'weightGrams': 8,
      });

      expect(coin.faceValue, 2.0);
      expect(coin.weightGrams, 8.0);
      expect(coin.currency, 'PLN');
      expect(coin.id, isNull);
      expect(coin.coinType, CoinType.other);
    });
  });

  group('CoinType', () {
    test('round-trips through value', () {
      for (final type in CoinType.values) {
        expect(CoinType.fromValue(type.value), type);
      }
    });

    test('isCirculating only for circulation coins', () {
      expect(CoinType.standard.isCirculating, isTrue);
      expect(CoinType.circulatingCommemorative.isCirculating, isTrue);
      expect(CoinType.collector.isCirculating, isFalse);
      expect(CoinType.local.isCirculating, isFalse);
    });
  });
}
