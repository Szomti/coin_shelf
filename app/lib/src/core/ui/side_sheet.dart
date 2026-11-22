import 'package:material_ui/material_ui.dart';

import 'layout_tokens.dart';

/// Opens a modal side sheet at the trailing edge of the window.
///
/// The sheet is at most [LayoutTokens.sideSheetMaxWidth] wide and closes on
/// Esc or a tap on the scrim. Pop the route (e.g. `Navigator.pop`) to close it
/// from inside.
Future<void> showModalSideSheet(
  BuildContext context, {
  required WidgetBuilder builder,
  String label = 'Side sheet',
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: Theme.of(context).colorScheme.scrim.withAlpha(0x52),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, animation, secondaryAnimation) {
      final theme = Theme.of(context);
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutTokens.sideSheetMaxWidth,
          ),
          child: SizedBox.expand(
            child: Material(
              color: theme.colorScheme.surfaceContainerLow,
              elevation: 1,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadiusDirectional.horizontal(
                  start: Radius.circular(Spacing.xl),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(child: builder(context)),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
            .animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
        child: child,
      );
    },
  );
}
