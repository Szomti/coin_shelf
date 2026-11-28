import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../core/ui/layout_tokens.dart';
import 'auth_view_models.dart';
import 'widgets/auth_form_card.dart';
import 'widgets/password_field.dart';

/// Registration form (`/register`).
///
/// Validates with the same rules as the server (`shared` validators) and shows
/// the server's field errors next to the fields. After registering, the user is
/// signed in and sent to [from] (default `/collection`).
class RegisterScreen extends ConsumerStatefulWidget {
  /// Creates the screen; [from] is the page the user wanted to open.
  const RegisterScreen({super.key, this.from});

  /// Path to return to after registering, if any.
  final String? from;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final user = await ref
        .read(registerViewModelProvider.notifier)
        .submit(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
        );
    if (user != null) {
      messenger.showSnackBar(
        SnackBar(content: Text('Welcome, ${user.displayName}')),
      );
    }
  }

  String? _validateConfirm(String? value) =>
      value == _password.text ? null : 'Passwords do not match.';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registerViewModelProvider);
    final viewModel = ref.read(registerViewModelProvider.notifier);
    final theme = Theme.of(context);

    return AuthFormCard(
      title: 'Register',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: validateDisplayName,
                forceErrorText: state.fieldErrors['displayName'],
                onChanged: (_) => viewModel.clearFieldError('displayName'),
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Spacing.lg),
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
                autofillHint: AutofillHints.newPassword,
                validator: validatePassword,
                helperText:
                    'At least $minPasswordLength characters, '
                    'with a letter and a digit',
                forceErrorText: state.fieldErrors['password'],
                textInputAction: TextInputAction.next,
                onChanged: (_) => viewModel.clearFieldError('password'),
              ),
              const SizedBox(height: Spacing.lg),
              PasswordField(
                controller: _confirm,
                label: 'Repeat password',
                autofillHint: AutofillHints.newPassword,
                validator: _validateConfirm,
                textInputAction: TextInputAction.done,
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
                    : const Text('Create account'),
              ),
              const SizedBox(height: Spacing.sm),
              TextButton(
                onPressed: () => context.go(
                  Uri(
                    path: '/login',
                    queryParameters: widget.from == null
                        ? null
                        : {'from': widget.from},
                  ).toString(),
                ),
                child: const Text('Already have an account? Sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
