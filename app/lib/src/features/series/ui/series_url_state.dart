import 'package:shared/shared.dart';

/// Everything the series screen shows, kept in the page URL.
///
/// `/series?q=kings&scope=all` is the list; `/series/detail?name=Polish+Kings
/// &status=owned&page=2` is a series, with the list state kept next to it, so
/// a wide window can show both panes and a narrow one can go back to the list
/// exactly as it was.
class SeriesUrlState {
  /// Creates a state; the defaults are what a bare `/series` shows.
  const SeriesUrlState({
    this.q,
    this.sort = SeriesSort.progress,
    this.scope = SeriesScope.owned,
    this.name,
    this.status = SeriesCoinStatus.missing,
    this.page = 1,
  });

  /// Reads the state from URL [params]; invalid values fall back to defaults.
  factory SeriesUrlState.fromParameters(Map<String, String> params) {
    String? text(String key) {
      final v = params[key]?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final page = int.tryParse(params['page'] ?? '');
    return SeriesUrlState(
      q: text('q'),
      sort: SeriesSort.tryParse(params['sort']) ?? SeriesSort.progress,
      scope: SeriesScope.tryParse(params['scope']) ?? SeriesScope.owned,
      name: text('name'),
      status:
          SeriesCoinStatus.tryParse(params['status']) ??
          SeriesCoinStatus.missing,
      page: page != null && page >= 1 ? page : 1,
    );
  }

  /// Search text for the series name.
  final String? q;

  /// Order of the list.
  final SeriesSort sort;

  /// Whether the list shows only collected series or all of them.
  final SeriesScope scope;

  /// Selected series, or `null` when none is open.
  final String? name;

  /// Which coins of the selected series are shown.
  final SeriesCoinStatus status;

  /// Page of the selected series' coins, 1-based.
  final int page;

  /// Same state with another search text; `null` clears it.
  SeriesUrlState withSearch(String? q) => SeriesUrlState(
    q: q,
    sort: sort,
    scope: scope,
    name: name,
    status: status,
    page: page,
  );

  /// Same state with another list order.
  SeriesUrlState withSort(SeriesSort sort) => SeriesUrlState(
    q: q,
    sort: sort,
    scope: scope,
    name: name,
    status: status,
    page: page,
  );

  /// Same state with another list scope.
  SeriesUrlState withScope(SeriesScope scope) => SeriesUrlState(
    q: q,
    sort: sort,
    scope: scope,
    name: name,
    status: status,
    page: page,
  );

  /// Opens series [name] (or closes the detail when `null`), at the first page
  /// of the default "missing" view.
  SeriesUrlState withName(String? name) =>
      SeriesUrlState(q: q, sort: sort, scope: scope, name: name);

  /// Same series with another coin filter, back on the first page.
  SeriesUrlState withStatus(SeriesCoinStatus status) => SeriesUrlState(
    q: q,
    sort: sort,
    scope: scope,
    name: name,
    status: status,
  );

  /// Same series and filter on another page.
  SeriesUrlState withPage(int page) => SeriesUrlState(
    q: q,
    sort: sort,
    scope: scope,
    name: name,
    status: status,
    page: page,
  );

  /// The URL of this state, without default values.
  String get location {
    final params = <String, String>{
      'q': ?q,
      if (sort != SeriesSort.progress) 'sort': sort.value,
      if (scope != SeriesScope.owned) 'scope': scope.value,
      if (name != null) ...{
        'name': name!,
        if (status != SeriesCoinStatus.missing) 'status': status.value,
        if (page != 1) 'page': '$page',
      },
    };
    return Uri(
      path: name == null ? '/series' : '/series/detail',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  @override
  bool operator ==(Object other) =>
      other is SeriesUrlState &&
      other.q == q &&
      other.sort == sort &&
      other.scope == scope &&
      other.name == name &&
      other.status == status &&
      other.page == page;

  @override
  int get hashCode => Object.hash(q, sort, scope, name, status, page);
}
