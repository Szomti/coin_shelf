/// How the list of series is ordered.
enum SeriesSort {
  /// Most complete series first.
  progress('progress'),

  /// Alphabetical by name.
  name('name');

  const SeriesSort(this.value);

  /// Wire value used in the query string.
  final String value;

  /// Returns the sort with the given wire [value], or `null`.
  static SeriesSort? tryParse(String? value) {
    for (final s in values) {
      if (s.value == value) return s;
    }
    return null;
  }
}

/// Which series are listed.
enum SeriesScope {
  /// Only series with at least one owned coin.
  owned('owned'),

  /// Every series of the catalogue.
  all('all');

  const SeriesScope(this.value);

  /// Wire value used in the query string.
  final String value;

  /// Returns the scope with the given wire [value], or `null`.
  static SeriesScope? tryParse(String? value) {
    for (final s in values) {
      if (s.value == value) return s;
    }
    return null;
  }
}

/// Which coins of a series are listed.
enum SeriesCoinStatus {
  /// Coins the user does not own yet.
  missing('missing'),

  /// Coins the user owns.
  owned('owned'),

  /// All coins of the series.
  all('all');

  const SeriesCoinStatus(this.value);

  /// Wire value used in the query string.
  final String value;

  /// Returns the status with the given wire [value], or `null`.
  static SeriesCoinStatus? tryParse(String? value) {
    for (final s in values) {
      if (s.value == value) return s;
    }
    return null;
  }
}

/// How much of one series the user owns.
class SeriesProgress {
  /// Creates the progress of the series [name].
  const SeriesProgress({
    required this.name,
    required this.totalCoins,
    required this.ownedCoins,
  });

  /// Parses the JSON produced by [toJson] (`percent` is recomputed).
  factory SeriesProgress.fromJson(Map<String, Object?> json) => SeriesProgress(
    name: json['name'] as String,
    totalCoins: json['totalCoins'] as int,
    ownedCoins: json['ownedCoins'] as int,
  );

  /// Name of the series.
  final String name;

  /// Number of coins in the series.
  final int totalCoins;

  /// Number of different coins of the series the user owns.
  final int ownedCoins;

  /// Completion in whole percent (rounded down, so 100 means complete).
  int get percent => totalCoins == 0 ? 0 : ownedCoins * 100 ~/ totalCoins;

  /// Whether the user owns every coin of the series.
  bool get isComplete => totalCoins > 0 && ownedCoins == totalCoins;

  /// Serializes the progress to JSON.
  Map<String, Object?> toJson() => {
    'name': name,
    'totalCoins': totalCoins,
    'ownedCoins': ownedCoins,
    'percent': percent,
  };
}
