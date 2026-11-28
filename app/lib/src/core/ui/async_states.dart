import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    this.icon = Icons.search_off,
    this.actionLabel,
    this.onAction,
  });

  /// Short statement, e.g. "No coins match your filters".
  final String message;

  /// Picture of the situation; "no match" by default.
  final IconData icon;

  /// Label of the action button; no button when `null`.
  final String? actionLabel;

  /// Called when the action button is tapped.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _MessageView(
    icon: icon,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Invitation for a guest to sign in, shown in place of a signed-in view.
///
/// The Sign in and Register buttons return the user to [from] afterwards, so
/// the tab the guest opened stays selected and keeps its context.
class SignInPrompt extends StatelessWidget {
  /// Creates the prompt; [from] is the in-app location to come back to.
  const SignInPrompt({
    super.key,
    required this.message,
    required this.from,
    this.icon = Icons.lock_outline,
  });

  /// What signing in unlocks, e.g. "Sign in to see your collection".
  final String message;

  /// Location to open after signing in.
  final String from;

  /// Picture of what is behind the sign-in.
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    String target(String path) =>
        Uri(path: path, queryParameters: {'from': from}).toString();
    return _MessageView(
      icon: icon,
      message: message,
      actionLabel: 'Sign in',
      onAction: () => context.go(target('/login')),
      secondaryLabel: 'Register',
      onSecondary: () => context.go(target('/register')),
    );
  }
}

/// Builds from an [AsyncValue] but keeps showing the last loaded data while a
/// new value loads, so a list does not flash empty on every query change.
///
/// [builder] gets the data to show (the current value, or the previous one
/// while loading; `null` before the first load or after an error) and whether
/// it is being refreshed. Give the widget a new key when the previous data must
/// not be reused, e.g. for another series.
class RetainedAsyncBuilder<T> extends StatefulWidget {
  /// Creates the builder for [value].
  const RetainedAsyncBuilder({
    super.key,
    required this.value,
    required this.builder,
  });

  /// Current state of the load.
  final AsyncValue<T> value;

  /// Builds the content for the data to show.
  final Widget Function(BuildContext context, T? data, bool refreshing) builder;

  @override
  State<RetainedAsyncBuilder<T>> createState() =>
      _RetainedAsyncBuilderState<T>();
}

class _RetainedAsyncBuilderState<T> extends State<RetainedAsyncBuilder<T>> {
  T? _last;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    if (value.hasValue) _last = value.value;
    final T? data = value.hasValue
        ? value.value
        : (value.isLoading && !value.hasError ? _last : null);
    final refreshing = value.isLoading && data != null;
    return widget.builder(context, data, refreshing);
  }
}

/// Thin progress bar shown above content that is being refreshed.
///
/// Always takes the same height, so the layout does not move when it appears.
class RefreshIndicatorBar extends StatelessWidget {
  /// Creates the bar; it is visible while [refreshing].
  const RefreshIndicatorBar({super.key, required this.refreshing});

  /// Whether new data is loading.
  final bool refreshing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 4,
    child: refreshing
        ? const LinearProgressIndicator(semanticsLabel: 'Loading')
        : null,
  );
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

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
            if (secondaryLabel != null) ...[
              const SizedBox(height: Spacing.sm),
              TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
