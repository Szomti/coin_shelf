import 'package:material_ui/material_ui.dart';

/// The Coin Shelf logo: a coin stack, a large and a small coin on a shelf.
///
/// Same drawing as `web/logo.svg`, but the colors come from the theme
/// ([ColorScheme.primary] background, [ColorScheme.onPrimary] shapes), so the
/// logo keeps its contrast in the light and the dark theme.
class CoinShelfLogo extends StatelessWidget {
  /// Creates the logo [size] logical pixels wide and high.
  const CoinShelfLogo({super.key, this.size = 40});

  /// Width and height of the logo.
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Coin Shelf',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _LogoPainter(
          background: colors.primary,
          foreground: colors.onPrimary,
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    // Geometry in the 512-unit space of web/logo.svg.
    canvas.scale(size.width / 512, size.height / 512);
    final bg = Paint()..color = background;
    final fg = Paint()..color = foreground;

    RRect pill(double x, double y, double w, double h) =>
        RRect.fromLTRBR(x, y, x + w, y + h, Radius.circular(h / 2));

    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 512, 512, const Radius.circular(112)),
      bg,
    );
    for (final y in const [299.0, 269.0, 239.0]) {
      canvas.drawRRect(pill(87, y, 77, 23), fg);
    }
    canvas.drawCircle(const Offset(261, 240), 82, fg);
    canvas.drawCircle(const Offset(397, 283), 39, fg);
    canvas.drawRRect(pill(67, 328, 378, 26), fg);

    final ring = Paint()
      ..color = background
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(const Offset(261, 240), 62, ring..strokeWidth = 11);
    canvas.drawCircle(const Offset(397, 283), 27, ring..strokeWidth = 7);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.background != background ||
      oldDelegate.foreground != foreground;
}
