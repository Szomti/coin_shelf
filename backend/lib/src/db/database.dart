import 'dart:io';

import 'package:dotenv/dotenv.dart';
import 'package:postgres/postgres.dart';

import '../config/env.dart';

/// Builds the PostgreSQL endpoint from `POSTGRES_*` variables.
///
/// `POSTGRES_HOST` / `POSTGRES_PORT` are optional and default to the
/// `docker-compose.yml` setup (`localhost:5432`).
Endpoint endpointFromEnv(DotEnv env) => Endpoint(
  host: env['POSTGRES_HOST'] ?? 'localhost',
  port: int.parse(env['POSTGRES_PORT'] ?? '5432'),
  database: requireEnv(env, 'POSTGRES_DB'),
  username: requireEnv(env, 'POSTGRES_USER'),
  password: requireEnv(env, 'POSTGRES_PASSWORD'),
);

/// Connection settings for the local (non-TLS) database.
const localConnectionSettings = ConnectionSettings(sslMode: SslMode.disable);

/// Applies every `*.sql` file from [directory] that was not applied yet.
///
/// Applied files are recorded in `schema_migrations`; each file runs in its
/// own transaction, so a failing migration leaves no half-created schema.
/// Returns the names of the newly applied migrations.
Future<List<String>> migrate(Connection connection, Directory directory) async {
  await connection.execute('''
    CREATE TABLE IF NOT EXISTS schema_migrations (
      name       TEXT PRIMARY KEY,
      applied_at TIMESTAMPTZ NOT NULL DEFAULT now()
    )
  ''');
  final applied = {
    for (final row in await connection.execute(
      'SELECT name FROM schema_migrations',
    ))
      row[0] as String,
  };

  final files =
      directory
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final newlyApplied = <String>[];
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    if (applied.contains(name)) continue;
    await connection.runTx((tx) async {
      // Simple protocol allows several statements in one file.
      await tx.execute(await file.readAsString(), queryMode: QueryMode.simple);
      await tx.execute(
        Sql.named('INSERT INTO schema_migrations (name) VALUES (@name)'),
        parameters: {'name': name},
      );
    });
    newlyApplied.add(name);
  }
  return newlyApplied;
}
