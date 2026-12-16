/// Exports the coin catalogue from the database to a seed file, so it can be
/// loaded later without a Numista API key
/// (`import_coins.dart --from-file db/seed/coins.json`).
///
/// Usage (from `backend/`):
///
/// ```sh
/// fvm dart run bin/export_coins.dart                    # db/seed/coins.json
/// fvm dart run bin/export_coins.dart --out other.json
/// ```
///
/// Requires `POSTGRES_*` in the root `.env`.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:backend/src/core/config/env.dart';
import 'package:backend/src/core/db/database.dart';
import 'package:backend/src/features/coins/coin_repository.dart';
import 'package:backend/src/features/coins/coin_seed.dart';
import 'package:postgres/postgres.dart';

final _parser = ArgParser()
  ..addOption(
    'out',
    help: 'Output file (defaults to backend/db/seed/coins.json).',
  )
  ..addFlag('help', abbr: 'h', negatable: false);

Future<void> main(List<String> arguments) async {
  final ArgResults args;
  try {
    args = _parser.parse(arguments);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n\n${_parser.usage}');
    exit(64);
  }
  if (args.flag('help')) {
    stdout.writeln(_parser.usage);
    return;
  }

  final out = args.option('out') != null
      ? File(args.option('out')!)
      : File.fromUri(Platform.script.resolve('../db/seed/coins.json'));

  final connection = await Connection.open(
    endpointFromEnv(loadEnv()),
    settings: localConnectionSettings,
  );
  try {
    final coins = await PostgresCoinRepository(connection).findAll();
    if (coins.isEmpty) {
      stderr.writeln('The coins table is empty - nothing to export.');
      exit(1);
    }
    await out.parent.create(recursive: true);
    await out.writeAsString(encodeCoinSeed(coins));
    stdout.writeln('Exported ${coins.length} coins to ${out.path}');
  } finally {
    await connection.close();
  }
}
