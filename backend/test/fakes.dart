import 'package:backend/src/app.dart';
import 'package:backend/src/features/auth/auth_service.dart';
import 'package:backend/src/features/auth/login_limiter.dart';
import 'package:backend/src/features/auth/password_hasher.dart';
import 'package:backend/src/features/auth/token_service.dart';
import 'package:backend/src/features/auth/user_repository.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/features/coins/coin_service.dart';
import 'package:shared/shared.dart';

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
  String? corsOrigin,
  FakeUserRepository? users,
  LoginLimiter? limiter,
  TokenService? tokens,
}) {
  final tokenService = tokens ?? testTokens();
  return AppDependencies(
    coinService: coinService,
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

  @override
  Future<Page<CatalogCoin>> search(CoinQuery query) async {
    searches++;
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
