import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/ui/async_states.dart';
import '../../../core/ui/layout_tokens.dart';
import 'series_url_state.dart';
import 'widgets/series_detail_pane.dart';
import 'widgets/series_list_pane.dart';

/// Series completion (`/series` and `/series/detail?name=…`), a list-detail
/// layout.
///
/// Compact and medium windows show one pane: the list, or the open series with
/// a Back button. From expanded up the list stays in a fixed pane and the open
/// series fills the rest (a placeholder until one is chosen). The open series
/// is part of the URL, so resizing the window never loses it: narrowing keeps
/// the series visible, widening a lone list adds the placeholder pane.
///
/// Guests see a sign-in prompt instead, since progress is per user.
class SeriesScreen extends ConsumerWidget {
  /// Creates the screen for the URL [state].
  const SeriesScreen({super.key, required this.state});

  /// What the URL asks for.
  final SeriesUrlState state;

  void _go(BuildContext context, SeriesUrlState next) =>
      context.go(next.location);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider) == null) {
      return SignInPrompt(
        message: 'Sign in to track your progress in each series',
        icon: Icons.checklist,
        from: state.location,
      );
    }
    final widthClass = context.widthClass;
    final margin = LayoutTokens.marginFor(widthClass);
    final hasSelection = state.name != null;
    void onChanged(SeriesUrlState next) => _go(context, next);

    final list = SeriesListPane(
      state: state,
      onChanged: onChanged,
      padding: EdgeInsets.fromLTRB(margin, Spacing.lg, margin, Spacing.lg),
    );

    if (!widthClass.isAtLeast(WindowWidthClass.expanded)) {
      if (!hasSelection) return list;
      return SeriesDetailPane(
        state: state,
        onChanged: onChanged,
        onBack: () => onChanged(state.withName(null)),
        padding: EdgeInsets.fromLTRB(margin, Spacing.sm, margin, Spacing.lg),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: LayoutTokens.fixedPaneWidthFor(widthClass),
          child: list,
        ),
        Expanded(
          child: hasSelection
              ? SeriesDetailPane(
                  state: state,
                  onChanged: onChanged,
                  padding: EdgeInsets.fromLTRB(
                    LayoutTokens.paneSpacer,
                    Spacing.lg,
                    margin,
                    Spacing.lg,
                  ),
                )
              : const _SelectPlaceholder(),
        ),
      ],
    );
  }
}

class _SelectPlaceholder extends StatelessWidget {
  const _SelectPlaceholder();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'Select a series',
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
