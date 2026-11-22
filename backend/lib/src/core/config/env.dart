import 'dart:io';

import 'package:dotenv/dotenv.dart';

/// Loads configuration from the process environment and the repository-root
/// `.env` file (values from the file win).
///
/// Works both when run from the repo root and from `backend/`.
DotEnv loadEnv() {
  final files = ['.env', '../.env'].where((p) => File(p).existsSync()).take(1);
  return DotEnv(includePlatformEnvironment: true, quiet: true)..load(files);
}

/// Returns the value of [key] or throws a readable error if it is missing.
String requireEnv(DotEnv env, String key) => env.getOrElse(
  key,
  () => throw StateError('Missing $key in .env (see .env.example).'),
);
