import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../../core/ui/formatters.dart';
import '../../../../core/ui/layout_tokens.dart';
import '../collection_item_form_view_model.dart';

/// Opens the dialog for adding a collection entry of [coin], or for editing
/// [item] when it is given.
///
/// Compact windows get a full-screen dialog with Save in the app bar, wider
/// ones a regular dialog at most 560dp wide. Resolves to `true` when the entry
/// was saved.
Future<bool> showCollectionItemDialog(
  BuildContext context, {
  required Coin coin,
  CollectionItem? item,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => _ItemDialogHost(coin: coin, item: item),
  );
  return saved ?? false;
}

class _ItemDialogHost extends ConsumerStatefulWidget {
  const _ItemDialogHost({required this.coin, required this.item});

  final Coin coin;
  final CollectionItem? item;

  @override
  ConsumerState<_ItemDialogHost> createState() => _ItemDialogHostState();
}

class _ItemDialogHostState extends ConsumerState<_ItemDialogHost> {
  // Keeps the typed values when the window is resized between the full-screen
  // and the regular layout.
  final _formKey = GlobalKey<_ItemFormState>();

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;
    final title = isEdit ? 'Edit entry' : 'Add to collection';
    final submitting = ref.watch(collectionItemFormProvider).isSubmitting;
    void save() => _formKey.currentState?.submit();
    final form = _ItemForm(key: _formKey, coin: widget.coin, item: widget.item);

    if (context.widthClass == WindowWidthClass.compact) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            title: Text(title),
            actions: [
              TextButton(
                onPressed: submitting ? null : save,
                child: submitting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
              const SizedBox(width: Spacing.sm),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(LayoutTokens.marginCompact),
            child: form,
          ),
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(LayoutTokens.dialogEdgeInset),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LayoutTokens.dialogMaxWidth,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.xl,
                Spacing.xl,
                Spacing.xl,
                Spacing.sm,
              ),
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.xl,
                  vertical: Spacing.sm,
                ),
                child: form,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: Spacing.sm),
                  FilledButton(
                    onPressed: submitting ? null : save,
                    child: submitting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemForm extends ConsumerStatefulWidget {
  const _ItemForm({super.key, required this.coin, required this.item});

  final Coin coin;
  final CollectionItem? item;

  @override
  ConsumerState<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<_ItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantity;
  late final TextEditingController _price;
  late final TextEditingController _notes;
  late final TextEditingController _date;
  DateTime? _acquiredOn;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _quantity = TextEditingController(text: '${item?.quantity ?? 1}');
    _price = TextEditingController(
      text: item?.pricePaidMinor == null
          ? ''
          : (item!.pricePaidMinor! / 100).toStringAsFixed(2),
    );
    _notes = TextEditingController(text: item?.notes ?? '');
    _acquiredOn = item?.acquiredOn;
    _date = TextEditingController(
      text: _acquiredOn == null ? '' : formatDay(_acquiredOn!),
    );
  }

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    _notes.dispose();
    _date.dispose();
    super.dispose();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickDate() async {
    final today = _today;
    final first = DateTime(widget.coin.minYear);
    final initial = _acquiredOn == null
        ? today
        : DateTime(_acquiredOn!.year, _acquiredOn!.month, _acquiredOn!.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first)
          ? first
          : (initial.isAfter(today) ? today : initial),
      firstDate: first,
      lastDate: today,
      helpText: 'Acquired on',
    );
    if (picked == null) return;
    ref.read(collectionItemFormProvider.notifier).clearFieldError('acquiredOn');
    setState(() {
      _acquiredOn = picked;
      _date.text = formatDay(picked);
    });
  }

  void _clearDate() {
    ref.read(collectionItemFormProvider.notifier).clearFieldError('acquiredOn');
    setState(() {
      _acquiredOn = null;
      _date.clear();
    });
  }

  String? _validateDate(String? _) {
    final date = _acquiredOn;
    if (date == null) return null;
    if (date.year < widget.coin.minYear) {
      return 'The coin was not minted before ${widget.coin.minYear}.';
    }
    if (date.isAfter(_today)) return 'The date cannot be in the future.';
    return null;
  }

  /// Validates the fields and, when they are valid, saves the entry.
  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;
    final price = _price.text.trim();
    final notes = _notes.text.trim();
    final request = CollectionItemRequest(
      coinId: widget.coin.id,
      quantity: int.parse(_quantity.text.trim()),
      acquiredOn: _acquiredOn == null
          ? null
          : DateTime.utc(
              _acquiredOn!.year,
              _acquiredOn!.month,
              _acquiredOn!.day,
            ),
      pricePaidMinor: price.isEmpty ? null : parsePriceToMinor(price),
      notes: notes.isEmpty ? null : notes,
    );
    final saved = await ref
        .read(collectionItemFormProvider.notifier)
        .save(request, itemId: widget.item?.id);
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collectionItemFormProvider);
    final viewModel = ref.read(collectionItemFormProvider.notifier);
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.coin.title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Spacing.lg),
          TextFormField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => submit(),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validateQuantity,
            forceErrorText: state.fieldErrors['quantity'],
            onChanged: (_) => viewModel.clearFieldError('quantity'),
            decoration: const InputDecoration(
              labelText: 'Quantity',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          TextFormField(
            controller: _date,
            readOnly: true,
            onTap: _pickDate,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: _validateDate,
            forceErrorText: state.fieldErrors['acquiredOn'],
            decoration: InputDecoration(
              labelText: 'Acquired on',
              hintText: 'Optional',
              border: const OutlineInputBorder(),
              suffixIcon: _acquiredOn == null
                  ? IconButton(
                      tooltip: 'Pick a date',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: _pickDate,
                    )
                  : IconButton(
                      tooltip: 'Clear date',
                      icon: const Icon(Icons.close),
                      onPressed: _clearDate,
                    ),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => submit(),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validatePrice,
            forceErrorText: state.fieldErrors['price'],
            onChanged: (_) => viewModel.clearFieldError('price'),
            decoration: const InputDecoration(
              labelText: 'Price paid (PLN)',
              hintText: 'Optional, e.g. 12.50',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          TextFormField(
            controller: _notes,
            maxLength: maxNotesLength,
            maxLines: 3,
            minLines: 2,
            keyboardType: TextInputType.multiline,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validateNotes,
            forceErrorText: state.fieldErrors['notes'],
            onChanged: (_) => viewModel.clearFieldError('notes'),
            decoration: const InputDecoration(
              labelText: 'Notes',
              hintText: 'Optional',
              border: OutlineInputBorder(),
            ),
          ),
          if (state.formError != null) ...[
            const SizedBox(height: Spacing.sm),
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
        ],
      ),
    );
  }
}
