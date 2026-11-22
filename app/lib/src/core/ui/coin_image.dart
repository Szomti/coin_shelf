import 'package:material_ui/material_ui.dart';

/// Coin picture shown whole (never cropped or stretched).
///
/// Falls back to a neutral placeholder when [url] is missing or fails to load.
class CoinImage extends StatelessWidget {
  /// Creates the image.
  const CoinImage({super.key, required this.url, this.semanticLabel});

  /// Picture address; `null` shows the placeholder.
  final String? url;

  /// Description for screen readers.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: scheme.onSurfaceVariant,
      ),
    );
    final address = url;
    if (address == null) return placeholder;
    return Image.network(
      address,
      fit: BoxFit.contain,
      semanticLabel: semanticLabel,
      // Numista sends no CORS headers, so pictures cannot be fetched as bytes
      // on the web; an <img> element shows them without that restriction.
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
  }
}
