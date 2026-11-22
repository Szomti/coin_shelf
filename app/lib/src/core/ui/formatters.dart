import 'package:intl/intl.dart';
import 'package:shared/shared.dart';

final _number = NumberFormat('#,##0.##');
final _money = NumberFormat('#,##0.00');
final _date = DateFormat.yMMMd();

/// Display name of a currency code (`PLN` becomes `zł`).
String currencySymbol(String currency) => currency == 'PLN' ? 'zł' : currency;

/// Formats a nominal value, e.g. `2 zł` or `0.5 zł`.
String formatFaceValue(double value, String currency) =>
    '${_number.format(value)} ${currencySymbol(currency)}';

/// Formats a minting period, e.g. `2000` or `2000–2005`.
String formatYears(int minYear, int? maxYear) =>
    maxYear == null || maxYear == minYear ? '$minYear' : '$minYear–$maxYear';

/// Formats an amount in minor units (grosze), e.g. `12.50 zł`.
String formatMinorUnits(int minor, String currency) =>
    '${_money.format(minor / 100)} ${currencySymbol(currency)}';

/// Formats a calendar day, e.g. `Mar 5, 2024`.
String formatDay(DateTime date) => _date.format(date);

/// Formats a decimal measurement, e.g. `2.5`.
String formatNumber(num value) => _number.format(value);

/// Short label of a [CoinType] for chips and facts.
String coinTypeLabel(CoinType type) => switch (type) {
  CoinType.standard => 'Circulating',
  CoinType.circulatingCommemorative => 'Commemorative',
  CoinType.collector => 'Collector',
  CoinType.local => 'Local',
  CoinType.other => 'Other',
};
