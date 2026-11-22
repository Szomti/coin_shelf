/// Base URL of the REST API.
///
/// Override with `--dart-define=API_BASE_URL=https://host:port`.
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);
