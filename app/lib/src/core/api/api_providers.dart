import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../auth/session_controller.dart';
import '../config.dart';
import 'api_client.dart';

/// Provides the underlying HTTP client (overridden with a mock in tests).
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Provides the [ApiClient] bound to the current session.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    client: ref.watch(httpClientProvider),
    baseUrl: apiBaseUrl,
    tokenProvider: () => ref.read(sessionProvider)?.token,
    onUnauthorized: () {
      if (ref.read(sessionProvider) != null) {
        ref.read(sessionProvider.notifier).signOut();
      }
    },
  );
});
