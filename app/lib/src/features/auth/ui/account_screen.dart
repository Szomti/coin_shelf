import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/ui/layout_tokens.dart';
import 'auth_view_models.dart';

/// Account details and sign-out (`/account`).
class AccountScreen extends ConsumerWidget {
  /// Creates the screen.
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Checks the token with the server; a rejected token signs the app out.
    ref.watch(sessionCheckProvider);
    final user = ref.watch(sessionProvider)?.user;
    if (user == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return SelectionArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(context.windowMargin),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LayoutTokens.formMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Account', style: theme.textTheme.headlineSmall),
                const SizedBox(height: Spacing.lg),
                Card.outlined(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(user.displayName),
                        subtitle: const Text('Name'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.mail_outline),
                        title: Text(user.email),
                        subtitle: const Text('Email'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.xl),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonal(
                    onPressed: () => _signOut(context, ref),
                    child: const Text('Sign out'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _signOut(BuildContext context, WidgetRef ref) {
    // Grab everything needed first: this widget is gone after navigating.
    final session = ref.read(sessionProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    context.go('/');
    session.signOut();
    messenger.showSnackBar(const SnackBar(content: Text('Signed out')));
  }
}
