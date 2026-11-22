import 'package:shared/shared.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'core/http/json.dart';
import 'core/http/middleware.dart';
import 'features/coins/coin_controller.dart';
import 'features/coins/coin_service.dart';

/// Largest accepted request body.
const maxBodyBytes = 64 * 1024;

/// Everything the HTTP layer needs, injected so tests can use fakes.
class AppDependencies {
  /// Creates the dependency set.
  const AppDependencies({required this.coinService, this.corsOrigin});

  /// Catalogue logic.
  final CoinService coinService;

  /// The single origin allowed by CORS (`CORS_ORIGIN`); `null` disables CORS.
  final String? corsOrigin;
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
      )..mount(
        '/coins',
        const Pipeline()
            .addMiddleware(publicCache())
            .addHandler(CoinController(deps.coinService).router.call),
      );

  return const Pipeline()
      .addMiddleware(logRequests(logger: log == null ? null : (m, _) => log(m)))
      .addMiddleware(cors(deps.corsOrigin))
      .addMiddleware(securityHeaders())
      .addMiddleware(errorHandler(log: log))
      .addMiddleware(bodySizeLimit(maxBodyBytes))
      .addHandler(router.call);
}
