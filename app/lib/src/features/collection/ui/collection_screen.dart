import 'package:material_ui/material_ui.dart';

import '../../../core/ui/screen_placeholder.dart';

/// The signed-in user's collection (`/collection`).
class CollectionScreen extends StatelessWidget {
  /// Creates the screen.
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const ScreenPlaceholder(title: 'My collection');
}
