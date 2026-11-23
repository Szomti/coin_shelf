import 'package:shelf/shelf.dart';

/// Serves the OpenAPI description of the API and an interactive viewer.
///
/// - `GET /openapi.yaml` – the specification (`backend/openapi.yaml`),
/// - `GET /docs` – Swagger UI rendering it, with "Try it out" and a bearer
///   token form ("Authorize").
class DocsController {
  /// Creates the controller serving the YAML text [spec].
  const DocsController(this.spec);

  /// Path of the specification.
  static const specPath = '/openapi.yaml';

  /// Path of the interactive documentation page.
  static const docsPath = '/docs';

  /// Swagger UI version loaded from the CDN (pinned for reproducibility).
  static const swaggerUiVersion = '5.17.14';

  /// The OpenAPI document as YAML text.
  final String spec;

  /// Answers `GET /openapi.yaml`.
  Response specification(Request request) => Response.ok(
    spec,
    headers: {
      'content-type': 'application/yaml; charset=utf-8',
      'cache-control': 'no-cache',
    },
  );

  /// Answers `GET /docs`.
  Response page(Request request) => Response.ok(
    _page,
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': 'no-cache',
    },
  );

  static const _cdn =
      'https://cdn.jsdelivr.net/npm/swagger-ui-dist@$swaggerUiVersion';

  static const _page =
      '''
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Coin Shelf API</title>
  <link rel="stylesheet" href="$_cdn/swagger-ui.css">
  <style>body { margin: 0; }</style>
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="$_cdn/swagger-ui-bundle.js"></script>
  <script>
    window.ui = SwaggerUIBundle({
      url: '$specPath',
      dom_id: '#swagger-ui',
      deepLinking: true,
      persistAuthorization: true,
      displayRequestDuration: true,
      filter: true,
      tryItOutEnabled: false,
    });
  </script>
</body>
</html>
''';
}
