import 'dart:io';

import 'package:backend/src/app.dart';
import 'package:backend/src/core/config/env.dart';
import 'package:backend/src/core/db/database.dart';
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
import 'package:shelf/shelf_io.dart';

void main(List<String> args) async {
  final env = loadEnv();
  final tokens = TokenService(requireEnv(env, 'JWT_SECRET'));

  // One pool for the whole process (connections are reused between requests).
  final pool = createPool(env);

  final migrationsDir = Directory.fromUri(
    Platform.script.resolve('../db/migrations/'),
  );
  final applied = await migrate(pool, migrationsDir);
  print(
    applied.isEmpty
        ? 'Nothing to migrate'
        : 'Migrated (${applied.length}): ${applied.join(', ')}',
  );

  final coins = PostgresCoinRepository(pool);
  final collection = PostgresCollectionRepository(pool);

  final handler = buildHandler(
    AppDependencies(
      coinService: CoinService(coins, collection: collection),
      collectionService: CollectionService(collection, coins),
      seriesService: SeriesService(PostgresSeriesRepository(pool)),
      authService: AuthService(
        PostgresUserRepository(pool),
        const PasswordHasher(),
        tokens,
        LoginLimiter(),
      ),
      tokenService: tokens,
      corsOrigin: switch (env['CORS_ORIGIN']) {
        null || '' => null,
        final origin => origin,
      },
      openApiSpec: await File.fromUri(
        Platform.script.resolve('../openapi.yaml'),
      ).readAsString(),
    ),
  );

  // For running in containers, we respect the PORT environment variable.
  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final server = await serve(handler, InternetAddress.anyIPv4, port);
  print('Server listening on port ${server.port}');

  ProcessSignal.sigint.watch().listen((_) async {
    print('Shutting down...');
    await server.close();
    await pool.close();
    exit(0);
  });
}
