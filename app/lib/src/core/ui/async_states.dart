import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import 'layout_tokens.dart';

/// Message to show for [error], never a raw exception.
String errorMessage(Object error) =>
    error is ApiException ? error.message : 'Something went wrong';

/// Centered progress indicator for a loading screen or section.
class LoadingView extends StatelessWidget {
  /// Creates the view.
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(Spacing.xl),
      child: CircularProgressIndicator(),
    ),
  );
}

/// Error message with a Retry button.
class ErrorView extends StatelessWidget {
  /// Creates the view for [error].
  const ErrorView({super.key, required this.error, required this.onRetry});

  /// What went wrong; only its user-facing message is shown.
  final Object error;

  /// Called when the user taps Retry.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _MessageView(
      icon: Icons.error_outline,
      message: errorMessage(error),
      actionLabel: 'Retry',
      onAction: onRetry,
    );
  }
}

/// Explanation of an empty result with an optional action.
class EmptyView extends StatelessWidget {
  /// Creates the view.
  const EmptyView({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Short statement, e.g. "No coins match your filters".
  final String message;

  /// Label of the action button; no button when `null`.
  final String? actionLabel;

  /// Called when the action button is tapped.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _MessageView(
    icon: Icons.search_off,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: Spacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: Spacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
