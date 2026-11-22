import 'package:backend/src/app.dart';
import 'package:backend/src/features/auth/auth_service.dart';
import 'package:backend/src/features/auth/login_limiter.dart';
import 'package:backend/src/features/auth/password_hasher.dart';
import 'package:backend/src/features/auth/token_service.dart';
import 'package:backend/src/features/auth/user_repository.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:backend/src/features/collection/collection_repository.dart';
import 'package:backend/src/features/collection/collection_service.dart';
import 'package:backend/src/features/series/series_repository.dart';
import 'package:backend/src/features/series/series_service.dart';
import 'package:shared/shared.dart';

/// Series storage returning fixed data and remembering the last call.
class FakeSeriesRepository implements SeriesRepository {
  FakeSeriesRepository({this.known = const ['Euro']});

  /// Series names that "exist".
  final List<String> known;
  SeriesSort? lastSort;
  SeriesScope? lastScope;
  String? lastQ;
  SeriesCoinStatus? lastStatus;
  int? lastPage;

  @override
  Future<List<SeriesProgress>> progress(
    int userId, {
    String? q,
    required SeriesSort sort,
    required SeriesScope scope,
  }) async {
    lastQ = q;
    lastSort = sort;
    lastScope = scope;
    return const [SeriesProgress(name: 'Euro', totalCoins: 8, ownedCoins: 3)];
  }

  @override
  Future<bool> exists(String name) async => known.contains(name);

  @override
  Future<Page<CatalogCoin>> coins(
    int userId, {
    required String name,
    required SeriesCoinStatus status,
    required int page,
    required int pageSize,
  }) async {
    lastStatus = status;
    lastPage = page;
    return Page(items: const [], page: page, pageSize: pageSize, totalItems: 0);
  }
}

/// Users kept in a list; emails compare case-insensitively like the DB index.
class FakeUserRepository implements UserRepository {
  final records = <UserRecord>[];

  @override
  Future<UserRecord?> findByEmail(String email) async => records
      .where((r) => r.user.email.toLowerCase() == email.toLowerCase())
      .firstOrNull;

  @override
  Future<User?> findById(int id) async =>
      records.where((r) => r.user.id == id).firstOrNull?.user;

  @override
  Future<User> create({
    required String email,
    required String passwordHash,
    required String displayName,
  }) async {
    if (await findByEmail(email) != null) throw const DuplicateEmailException();
    final user = User(
      id: records.length + 1,
      email: email,
      displayName: displayName,
    );
    records.add(UserRecord(user, passwordHash));
    return user;
  }
}

/// Cheap bcrypt (cost 4) so tests stay fast.
const testHasher = PasswordHasher(cost: 4);

/// Token service with a fixed test secret.
TokenService testTokens({DateTime Function()? now}) =>
    TokenService('test-secret-test-secret-test-secret', now: now);

/// Builds dependencies with fake auth storage.
AppDependencies testDeps(
  CoinService coinService, {
  FakeCollectionRepository? collection,
  CoinRepository? coins,
  DateTime? today,
  String? corsOrigin,
  FakeUserRepository? users,
  LoginLimiter? limiter,
  TokenService? tokens,
  SeriesRepository? series,
}) {
  final tokenService = tokens ?? testTokens();
  return AppDependencies(
    coinService: coinService,
    collectionService: CollectionService(
      collection ?? FakeCollectionRepository(),
      coins ?? CountingRepository(),
      today: () => today ?? DateTime(2026, 6, 15),
    ),
    seriesService: SeriesService(series ?? FakeSeriesRepository()),
    authService: AuthService(
      users ?? FakeUserRepository(),
      testHasher,
      tokenService,
      limiter ?? LoginLimiter(),
    ),
    tokenService: tokenService,
    corsOrigin: corsOrigin,
  );
}

/// Repository that counts how often each method reaches the "database".
class CountingRepository implements CoinRepository {
  int searches = 0;
  int filterCalls = 0;
  int finds = 0;
  int? lastUserId;

  @override
  Future<Page<CatalogCoin>> search(CoinQuery query, {int? userId}) async {
    searches++;
    lastUserId = userId;
    return Page(
      items: const [],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: 0,
    );
  }

  @override
  Future<CatalogFilters> filters() async {
    filterCalls++;
    return const CatalogFilters(
      types: [],
      series: [],
      compositions: [],
      faceValues: [],
    );
  }

  @override
  Future<Coin?> findById(int id) async {
    finds++;
    return id == 1
        ? const Coin(
            id: 1,
            title: 'x',
            faceValue: 1,
            coinType: CoinType.standard,
            minYear: 2000,
          )
        : null;
  }
}

/// In-memory collection storage.
class FakeCollectionRepository implements CollectionRepository {
  final items = <StoredItem>[];
  CoinQuery? lastQuery;
  var _nextId = 1;

  @override
  Future<StoredItem?> findById(int id) async =>
      items.where((s) => s.item.id == id).firstOrNull;

  @override
  Future<List<CollectionItem>> listItems(int userId, {int? coinId}) async => [
    for (final s in items)
      if (s.userId == userId && (coinId == null || s.item.coinId == coinId))
        s.item,
  ];

  CollectionItem _build(int id, CollectionItemRequest r) => CollectionItem(
    id: id,
    coinId: r.coinId!,
    quantity: r.quantity!,
    acquiredOn: r.acquiredOn,
    pricePaidMinor: r.pricePaidMinor,
    notes: r.notes,
  );

  @override
  Future<CollectionItem> create(int userId, CollectionItemRequest r) async {
    final item = _build(_nextId++, r);
    items.add(StoredItem(userId, item));
    return item;
  }

  @override
  Future<CollectionItem> update(int id, CollectionItemRequest r) async {
    final index = items.indexWhere((s) => s.item.id == id);
    final item = _build(id, r);
    items[index] = StoredItem(items[index].userId, item);
    return item;
  }

  @override
  Future<void> delete(int id) async =>
      items.removeWhere((s) => s.item.id == id);

  @override
  Future<Page<CollectionEntry>> search(int userId, CoinQuery query) async {
    lastQuery = query;
    return Page(
      items: const [],
      page: query.page,
      pageSize: query.pageSize,
      totalItems: 0,
    );
  }

  @override
  Future<CollectionStats> stats(int userId) async => CollectionStats(
    uniqueCoins: items.where((s) => s.userId == userId).length,
    totalQuantity: 0,
    totalSpentMinor: 0,
    completedSeries: 0,
  );
}
