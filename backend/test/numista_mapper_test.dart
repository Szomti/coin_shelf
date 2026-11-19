import 'package:backend/src/numista/numista_mapper.dart';
import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('coinFromNumista', () {
    final type = <String, Object?>{
      'id': 1234,
      'url': 'https://en.numista.com/1234',
      'title': '2 Zlotys (Year 2000)',
      'object_type': {'id': 2, 'name': 'Circulating commemorative coins'},
      'series': 'Polish Kings and Princes',
      'min_year': 2000,
      'max_year': 2000,
      'value': {'text': '2 Zlotys', 'numeric_value': 2},
      'composition': {'text': 'Nordic gold'},
      'weight': 8.15,
      'size': 27,
      'thickness': 1.8,
      'obverse': {
        'description': '<p>Eagle</p>',
        'picture': 'https://example.com/o-original.jpg',
        'thumbnail': 'https://example.com/o-180.jpg',
        'picture_copyright': 'Narodowy Bank Polski',
      },
      'reverse': {
        'description': '',
        'picture': 'https://example.com/r-original.jpg',
        'thumbnail': 'https://example.com/r-180.jpg',
        'picture_copyright': 'Narodowy Bank Polski',
      },
    };

    test('maps fields and strips HTML', () {
      final coin = coinFromNumista(type);

      expect(coin.numistaId, 1234);
      expect(coin.faceValue, 2.0);
      expect(coin.coinType, CoinType.circulatingCommemorative);
      expect(coin.series, 'Polish Kings and Princes');
      expect(coin.minYear, 2000);
      expect(coin.composition, 'Nordic gold');
      expect(coin.diameterMm, 27.0);
      expect(coin.obverseDescription, 'Eagle');
      expect(coin.reverseDescription, isNull);
      expect(coin.reverseImageUrl, 'https://example.com/r-original.jpg');
      expect(coin.obverseThumbnailUrl, 'https://example.com/o-180.jpg');
      expect(coin.imageCredit, 'Narodowy Bank Polski');
    });

    test('maps Numista object types', () {
      CoinType typeFor(int id) => coinFromNumista({
        ...type,
        'object_type': {'id': id},
      }).coinType;

      expect(typeFor(1), CoinType.standard);
      expect(typeFor(3), CoinType.collector);
      expect(typeFor(5), CoinType.local);
      expect(typeFor(147), CoinType.other);
    });

    test('handles missing optional sections (local tokens)', () {
      final coin = coinFromNumista({
        'id': 1,
        'title': '5 Nurtów - Gmina Kolbaskowo',
        'min_year': 1995,
      });

      expect(coin.faceValue, 0);
      expect(coin.coinType, CoinType.other);
      expect(coin.maxYear, isNull);
      expect(coin.obverseImageUrl, isNull);
      expect(coin.imageCredit, isNull);
    });
  });

  group('imageCreditFromNumista', () {
    test('adds license when present', () {
      final side = {
        'picture_copyright': 'alitreos',
        'picture_license_name': 'CC BY-NC',
      };
      expect(imageCreditFromNumista(side, side), 'alitreos (CC BY-NC)');
    });

    test('lists both sides when they differ', () {
      expect(
        imageCreditFromNumista(
          {'picture_copyright': 'Numista'},
          {'picture_copyright': 'Nestor'},
        ),
        'Numista, Nestor',
      );
    });

    test('uses the side that has a credit', () {
      expect(
        imageCreditFromNumista({}, {'picture_copyright': 'Nestor'}),
        'Nestor',
      );
    });
  });
}
