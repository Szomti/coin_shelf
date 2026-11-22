import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../core/ui/layout_tokens.dart';
import 'auth_view_models.dart';
import 'widgets/auth_form_card.dart';
import 'widgets/password_field.dart';

/// Sign-in form (`/login`).
///
/// After a successful sign-in the router sends the user to [from] (default
/// `/collection`).
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates the screen; [from] is the page the user wanted to open.
  const LoginScreen({super.key, this.from});

  /// Path to return to after signing in, if any.
  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final user = await ref
        .read(loginViewModelProvider.notifier)
        .submit(email: _email.text, password: _password.text);
    if (user != null) {
      messenger.showSnackBar(
        SnackBar(content: Text('Welcome, ${user.displayName}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginViewModelProvider);
    final viewModel = ref.read(loginViewModelProvider.notifier);
    final theme = Theme.of(context);

    return AuthFormCard(
      title: 'Sign in',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: validateEmail,
                forceErrorText: state.fieldErrors['email'],
                onChanged: (_) => viewModel.clearFieldError('email'),
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              PasswordField(
                controller: _password,
                label: 'Password',
                autofillHint: AutofillHints.password,
                validator: validateLoginPassword,
                forceErrorText: state.fieldErrors['password'],
                textInputAction: TextInputAction.done,
                onChanged: (_) => viewModel.clearFieldError('password'),
                onSubmitted: (_) => _submit(),
              ),
              if (state.formError != null) ...[
                const SizedBox(height: Spacing.lg),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.formError!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: Spacing.xl),
              FilledButton(
                onPressed: state.isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, LayoutTokens.minTouchTarget),
                ),
                child: state.isSubmitting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sign in'),
              ),
              const SizedBox(height: Spacing.sm),
              TextButton(
                onPressed: () => context.go(
                  Uri(
                    path: '/register',
                    queryParameters: widget.from == null
                        ? null
                        : {'from': widget.from},
                  ).toString(),
                ),
                child: const Text("Don't have an account? Register"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
