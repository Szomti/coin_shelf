import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('SeriesProgress', () {
    SeriesProgress progress(int total, int owned) =>
        SeriesProgress(name: 'x', totalCoins: total, ownedCoins: owned);

    test('percent rounds down, so 100 means complete', () {
      expect(progress(3, 2).percent, 66);
      expect(progress(200, 199).percent, 99);
      expect(progress(4, 4).percent, 100);
      expect(progress(5, 0).percent, 0);
    });

    test('an empty series is 0 percent and never complete', () {
      expect(progress(0, 0).percent, 0);
      expect(progress(0, 0).isComplete, isFalse);
    });

    test('isComplete only when every coin is owned', () {
      expect(progress(4, 4).isComplete, isTrue);
      expect(progress(4, 3).isComplete, isFalse);
    });

    test('JSON carries percent and fromJson recomputes it', () {
      final json = progress(8, 3).toJson();
      expect(json['percent'], 37);
      final back = SeriesProgress.fromJson({...json, 'percent': 99});
      expect(back.percent, 37);
    });
  });

  test('enums parse only their wire values', () {
    expect(SeriesSort.tryParse('name'), SeriesSort.name);
    expect(SeriesSort.tryParse('NAME'), isNull);
    expect(SeriesScope.tryParse('all'), SeriesScope.all);
    expect(SeriesCoinStatus.tryParse('missing'), SeriesCoinStatus.missing);
    expect(SeriesCoinStatus.tryParse(null), isNull);
  });
}
