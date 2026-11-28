import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Password input with a button that shows or hides the text.
class PasswordField extends StatefulWidget {
  /// Creates the field.
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.autofillHint,
    required this.validator,
    this.forceErrorText,
    this.helperText,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  /// Supporting text under the field, e.g. the password rules.
  final String? helperText;

  /// Holds the typed text.
  final TextEditingController controller;

  /// Label of the field.
  final String label;

  /// Autofill hint, e.g. [AutofillHints.password] or [AutofillHints.newPassword].
  final String autofillHint;

  /// Returns an error message, or `null` when the text is valid.
  final FormFieldValidator<String> validator;

  /// Error from the server that overrides the validator until the user edits.
  final String? forceErrorText;

  /// Keyboard action button.
  final TextInputAction? textInputAction;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the user presses Enter or the keyboard action.
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscured,
      autofillHints: [widget.autofillHint],
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: widget.validator,
      forceErrorText: widget.forceErrorText,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      inputFormatters: [LengthLimitingTextInputFormatter(128)],
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        helperMaxLines: 2,
        errorMaxLines: 2,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: _obscured ? 'Show password' : 'Hide password',
          icon: Icon(_obscured ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      ),
    );
  }
}
