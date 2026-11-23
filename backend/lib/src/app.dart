import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'core/http/json.dart';
import 'core/http/middleware.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_middleware.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/token_service.dart';
import 'features/coins/coin_controller.dart';
import 'features/collection/collection_controller.dart';
import 'features/collection/collection_service.dart';
import 'features/coins/coin_service.dart';
import 'features/docs/docs_controller.dart';
import 'features/series/series_controller.dart';
import 'features/series/series_service.dart';

/// Largest accepted request body.
const maxBodyBytes = 64 * 1024;

/// Everything the HTTP layer needs, injected so tests can use fakes.
class AppDependencies {
  /// Creates the dependency set.
  const AppDependencies({
    required this.coinService,
    required this.authService,
    required this.collectionService,
    required this.seriesService,
    required this.tokenService,
    this.corsOrigin,
    this.openApiSpec,
  });

  /// Series progress of the signed-in user.
  final SeriesService seriesService;

  /// Catalogue logic.
  final CoinService coinService;

  /// The signed-in user's collection.
  final CollectionService collectionService;

  /// Registration and login logic.
  final AuthService authService;

  /// Verifies the bearer tokens of incoming requests.
  final TokenService tokenService;

  /// The single origin allowed by CORS (`CORS_ORIGIN`); `null` disables CORS.
  final String? corsOrigin;

  /// OpenAPI document (YAML) served at `/openapi.yaml` and rendered at `/docs`;
  /// `null` leaves both routes out.
  final String? openApiSpec;
}

/// Builds the complete request handler: middleware pipeline plus routes.
///
/// `cors` and `securityHeaders` wrap `errorHandler`, so error responses carry
/// those headers too (the browser app must be able to read error messages).
Handler buildHandler(AppDependencies deps, {void Function(String)? log}) {
  final router =
      Router(
          notFoundHandler: (request) => jsonResponse(
            const ApiError('Route not found').toJson(),
            status: 404,
          ),
        )
        ..mount('/auth', AuthController(deps.authService).router.call)
        ..mount(
          '/me/collection',
          const Pipeline()
              .addMiddleware(requireAuth())
              .addHandler(
                CollectionController(deps.collectionService).router.call,
              ),
        )
        ..mount(
          '/me/series',
          const Pipeline()
              .addMiddleware(requireAuth())
              .addHandler(SeriesController(deps.seriesService).router.call),
        )
        ..mount(
          '/coins',
          const Pipeline()
              .addMiddleware(publicCache())
              .addHandler(CoinController(deps.coinService).router.call),
        );
  if (deps.openApiSpec case final spec?) {
    final docs = DocsController(spec);
    router
      ..get(DocsController.specPath, docs.specification)
      ..get(DocsController.docsPath, docs.page);
  }

  return const Pipeline()
      .addMiddleware(logRequests(logger: log == null ? null : (m, _) => log(m)))
      .addMiddleware(cors(deps.corsOrigin))
      .addMiddleware(securityHeaders())
      .addMiddleware(errorHandler(log: log))
      .addMiddleware(bodySizeLimit(maxBodyBytes))
      .addMiddleware(authMiddleware(deps.tokenService))
      .addHandler(router.call);
}
