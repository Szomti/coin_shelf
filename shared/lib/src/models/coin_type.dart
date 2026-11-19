/// Kind of a coin, which tells whether it is used in everyday circulation.
///
/// [value] is the string stored in the database and sent in JSON.
enum CoinType {
  /// Regular circulation coins (1 gr – 5 zł).
  standard('standard'),

  /// Commemorative coins released into circulation (e.g. 2 zł Nordic Gold).
  circulatingCommemorative('circulating_commemorative'),

  /// Collector coins (silver, gold), sold by the central bank, not circulating.
  collector('collector'),

  /// Local tokens issued by towns or companies; not official coins.
  local('local'),

  /// Anything else.
  other('other');

  const CoinType(this.value);

  /// Database / JSON representation.
  final String value;

  /// Whether coins of this type are found in everyday circulation.
  bool get isCirculating =>
      this == standard || this == circulatingCommemorative;

  /// Parses [value]; unknown values map to [other].
  static CoinType fromValue(String? value) =>
      values.firstWhere((t) => t.value == value, orElse: () => other);
}
