/// Imports the catalogue of Polish coins (all types issued in the given years)
/// into the `coins` table, either from the Numista API or from a seed file
/// written by `export_coins.dart`.
///
/// Usage (from `backend/`):
///
/// ```sh
/// fvm dart run bin/import_coins.dart --from-file db/seed/coins.json  # no API key
/// fvm dart run bin/import_coins.dart            # full import from Numista
/// fvm dart run bin/import_coins.dart --limit 5  # quick test
/// fvm dart run bin/import_coins.dart --dry-run  # no database, just print
/// ```
///
/// Requires `POSTGRES_*` in the root `.env`, and `NUMISTA_API_KEY` unless
/// `--from-file` is given. API responses are cached in
/// `backend/.cache/numista/`, so re-running the script is cheap and an
/// interrupted import (quota hit) can be resumed.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/core/config/env.dart';
import 'package:backend/src/core/db/database.dart';
import 'package:backend/src/features/coins/coin_seed.dart';
import 'package:backend/src/numista/numista_client.dart';
import 'package:backend/src/numista/numista_mapper.dart';
import 'package:dotenv/dotenv.dart';
import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

final _parser = ArgParser()
  ..addOption(
    'from-file',
    help:
        'Load coins from a seed file (e.g. db/seed/coins.json) instead of '
        'the Numista API. No API key needed.',
  )
  ..addOption('from', defaultsTo: '1995', help: 'First year of issue.')
  ..addOption('to', help: 'Last year of issue (defaults to the current year).')
  ..addOption('limit', help: 'Maximum number of coins (for testing).')
  ..addOption(
    'issuer',
    help: 'Numista issuer code (looked up by the name "Poland" by default).',
  )
  ..addFlag(
    'dry-run',
    negatable: false,
    help: 'Do not write to the database, only print.',
  )
  ..addFlag('no-cache', negatable: false, help: 'Ignore cached API responses.')
  ..addFlag('help', abbr: 'h', negatable: false);

Future<void> main(List<String> arguments) async {
  final ArgResults args;
  try {
    args = _parser.parse(arguments);
  } on FormatException catch (e) {
    _fail('${e.message}\n\n${_parser.usage}');
  }
  if (args.flag('help')) {
    stdout.writeln(_parser.usage);
    return;
  }

  final from = int.parse(args.option('from')!);
  final to = int.parse(args.option('to') ?? '${DateTime.now().year}');
  final limit = int.tryParse(args.option('limit') ?? '');
  final dryRun = args.flag('dry-run');

  final env = loadEnv();
  final seedPath = args.option('from-file');
  if (seedPath != null) {
    var coins = await _readSeed(seedPath);
    if (limit != null && coins.length > limit) coins = coins.sublist(0, limit);
    stdout.writeln('Read ${coins.length} coins from $seedPath');
    if (dryRun) {
      stdout.writeln('--dry-run: skipping database write.');
    } else if (coins.isNotEmpty) {
      await _save(env, coins);
    }
    return;
  }

  final String apiKey;
  try {
    apiKey = requireEnv(env, 'NUMISTA_API_KEY');
  } on StateError catch (e) {
    _fail(e.message);
  }
  final numista = NumistaClient(
    apiKey: apiKey,
    cacheDir: args.flag('no-cache') ? null : Directory('.cache/numista'),
  );

  final coins = <Coin>[];
  NumistaException? stoppedBy;
  try {
    final issuer = args.option('issuer') ?? await _findPolandIssuer(numista);
    stdout.writeln('Issuer: $issuer, years $from-$to');

    final candidates = await numista
        .searchCoinTypes(issuer: issuer, date: '$from-$to')
        .toList();
    stdout.writeln('Coin types found: ${candidates.length}');

    for (final candidate in candidates) {
      if (limit != null && coins.length >= limit) break;
      final id = candidate['id'] as int;
      final coin = coinFromNumista(await numista.type(id));
      coins.add(coin);
      stdout.writeln('  [${coins.length}] ${coin.minYear} ${coin.title}');
    }
  } on NumistaException catch (e) {
    if (!e.isQuotaExceeded) rethrow;
    // Keep what we have; cached responses let the next run continue.
    stoppedBy = e;
    stderr.writeln(
      '\nNumista request quota exceeded - saving ${coins.length} fetched '
      'coins. Run again later; cached responses will be reused.',
    );
  } finally {
    numista.close();
  }

  stdout.writeln(
    'Fetched ${coins.length} coins (network requests: '
    '${numista.networkRequests}, the rest from cache).',
  );

  if (dryRun) {
    stdout.writeln('--dry-run: skipping database write.');
  } else if (coins.isNotEmpty) {
    await _save(env, coins);
  }

  if (stoppedBy != null) exitCode = 2;
}

/// Reads and parses the seed file at [path].
Future<List<Coin>> _readSeed(String path) async {
  final file = File(path);
  if (!file.existsSync()) _fail('Seed file not found: $path');
  try {
    return decodeCoinSeed(await file.readAsString());
  } on FormatException catch (e) {
    _fail('Invalid seed file $path: ${e.message}');
  }
}

/// Finds the Numista issuer code of the current Republic of Poland.
Future<String> _findPolandIssuer(NumistaClient numista) async {
  final issuers = await numista.issuers();
  // Numista also lists catalogue sections (e.g. `poland_section`) that group
  // historical issuers; they are not issuers themselves.
  final exact = issuers
      .where((i) => i['name'] == 'Poland')
      .where((i) => !(i['code'] as String).endsWith('_section'))
      .toList();
  if (exact.length == 1) return exact.single['code'] as String;

  final similar = issuers
      .where((i) => RegExp('Poland|Polish').hasMatch(i['name'] as String))
      .map((i) => '  ${i['code']}  ${i['name']}')
      .join('\n');
  _fail(
    'Could not find a unique issuer named "Poland". Pass --issuer:\n$similar',
  );
}

Future<void> _save(DotEnv env, List<Coin> coins) async {
  final connection = await Connection.open(
    endpointFromEnv(env),
    settings: localConnectionSettings,
  );
  try {
    final migrations = Directory.fromUri(
      Platform.script.resolve('../db/migrations/'),
    );
    final applied = await migrate(connection, migrations);
    if (applied.isNotEmpty) {
      stdout.writeln('Migrations applied: ${applied.join(', ')}');
    }

    // One transaction: either the whole import lands, or nothing changes.
    final inserted = await connection.runTx((tx) async {
      final repository = PostgresCoinRepository(tx);
      var inserted = 0;
      for (final coin in coins) {
        if (await repository.upsertByNumistaId(coin)) inserted++;
      }
      return inserted;
    });
    stdout.writeln('Saved: $inserted new, ${coins.length - inserted} updated.');
  } finally {
    await connection.close();
  }
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(64);
}
