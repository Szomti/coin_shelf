import 'dart:convert';
import 'dart:io';

import 'package:backend/src/features/coins/coin_seed.dart';
import 'package:shared/shared.dart';
import 'package:test/test.dart';

const _full = Coin(
  id: 42,
  numistaId: 1234,
  title: '2 Zlotys (Bust of Sigismund II Augustus)',
  faceValue: 2,
  coinType: CoinType.circulatingCommemorative,
  series: 'Polish Kings and Princes',
  minYear: 1996,
  maxYear: 1996,
  composition: 'Nordic gold',
  weightGrams: 8.15,
  diameterMm: 27,
  thicknessMm: 2,
  obverseDescription: 'Polish Emblem',
  reverseDescription: 'Bust of Zygmunt II August',
  obverseImageUrl: 'https://example.com/o.jpg',
  reverseImageUrl: 'https://example.com/r.jpg',
  obverseThumbnailUrl: 'https://example.com/o-180.jpg',
  reverseThumbnailUrl: 'https://example.com/r-180.jpg',
  imageCredit: 'NBP',
  numistaUrl: 'https://en.numista.com/1234',
);

const _minimal = Coin(
  numistaId: 5,
  title: '1 Grosz',
  faceValue: 0.01,
  coinType: CoinType.standard,
  minYear: 1990,
);

Map<String, Object?> _withoutId(Coin coin) => coin.toJson()..remove('id');

void main() {
  group('encodeCoinSeed / decodeCoinSeed', () {
    test('round-trips every field except the database id', () {
      final decoded = decodeCoinSeed(encodeCoinSeed([_full, _minimal]));

      expect(decoded, hasLength(2));
      expect(decoded[0].id, isNull);
      expect(_withoutId(decoded[0]), _withoutId(_full));
      expect(_withoutId(decoded[1]), _withoutId(_minimal));
    });

    test('keeps the order of coins', () {
      final decoded = decodeCoinSeed(encodeCoinSeed([_minimal, _full]));
      expect(decoded.map((c) => c.numistaId), [5, 1234]);
    });

    test('writes one coin per line and no ids', () {
      final text = encodeCoinSeed([_full, _minimal]);
      final coinLines = const LineSplitter()
          .convert(text)
          .where((l) => l.trimLeft().startsWith('{"'))
          .toList();
      expect(coinLines, hasLength(2));
      expect(text, isNot(contains('"id"')));
    });

    test('refuses to encode a coin without numistaId', () {
      const coin = Coin(
        title: 'x',
        faceValue: 1,
        coinType: CoinType.other,
        minYear: 2000,
      );
      expect(() => encodeCoinSeed([coin]), throwsArgumentError);
    });

    test('rejects invalid input with a FormatException', () {
      final valid = _withoutId(_minimal);
      for (final source in [
        'not json',
        '[]',
        jsonEncode({'version': 99, 'coins': <Object>[]}),
        jsonEncode({'version': coinSeedVersion}),
        jsonEncode({
          'version': coinSeedVersion,
          'coins': ['x'],
        }),
        jsonEncode({
          'version': coinSeedVersion,
          'coins': [
            {...valid, 'numistaId': null},
          ],
        }),
        jsonEncode({
          'version': coinSeedVersion,
          'coins': [
            {...valid, 'title': 7},
          ],
        }),
      ]) {
        expect(
          () => decodeCoinSeed(source),
          throwsFormatException,
          reason: source,
        );
      }
    });
  });

  test('the committed seed file parses and has unique Numista ids', () {
    final file = File('db/seed/coins.json');
    final coins = decodeCoinSeed(file.readAsStringSync());

    expect(coins, isNotEmpty);
    expect(coins.map((c) => c.numistaId).toSet(), hasLength(coins.length));
  });
}
