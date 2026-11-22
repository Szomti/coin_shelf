import 'package:coin_shelf/src/core/ui/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared/shared.dart';

void main() {
  test('formatFaceValue drops trailing zeros and uses zł for PLN', () {
    expect(formatFaceValue(2, 'PLN'), '2 zł');
    expect(formatFaceValue(0.5, 'PLN'), '0.5 zł');
    expect(formatFaceValue(0.01, 'PLN'), '0.01 zł');
    expect(formatFaceValue(1000, 'PLN'), '1,000 zł');
    expect(formatFaceValue(5, 'EUR'), '5 EUR');
  });

  test('formatYears shows a single year or a range', () {
    expect(formatYears(2000, null), '2000');
    expect(formatYears(2000, 2000), '2000');
    expect(formatYears(2000, 2005), '2000–2005');
  });

  test('formatMinorUnits converts grosze', () {
    expect(formatMinorUnits(1250, 'PLN'), '12.50 zł');
    expect(formatMinorUnits(5, 'PLN'), '0.05 zł');
    expect(formatMinorUnits(123456, 'PLN'), '1,234.56 zł');
  });

  test('coinTypeLabel covers every type', () {
    for (final type in CoinType.values) {
      expect(coinTypeLabel(type), isNotEmpty);
    }
    expect(coinTypeLabel(CoinType.standard), 'Circulating');
  });
}
