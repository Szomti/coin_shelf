import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/coin_shelf_logo.dart';
import '../../../../core/ui/layout_tokens.dart';

/// Centered card with a title for the sign-in and registration forms.
///
/// The card is at most [LayoutTokens.formMaxWidth] wide, so fields and buttons
/// are never stretched across a large window; the page scrolls when the
/// content (or the text scale) does not fit.
class AuthFormCard extends StatelessWidget {
  /// Creates a card showing [title] above [child].
  const AuthFormCard({super.key, required this.title, required this.child});

  /// Heading of the form.
  final String title;

  /// Form content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.windowMargin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutTokens.formMaxWidth,
          ),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: CoinShelfLogo(size: 56)),
                  const SizedBox(height: Spacing.lg),
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: Spacing.lg),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
