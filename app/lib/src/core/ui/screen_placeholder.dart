import 'package:material_ui/material_ui.dart';

import 'layout_tokens.dart';

/// Temporary body of a screen that is not implemented yet.
class ScreenPlaceholder extends StatelessWidget {
  /// Creates a placeholder showing [title].
  const ScreenPlaceholder({super.key, required this.title});

  /// Screen name.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.windowMargin),
        child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
      ),
    );
  }
}
