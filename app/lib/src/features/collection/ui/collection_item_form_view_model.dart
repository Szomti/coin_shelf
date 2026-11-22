import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared/shared.dart';

import '../../../core/api/api_client.dart';
import 'collection_view_model.dart';

/// State of the add/edit entry form.
class ItemFormState {
  /// Creates a state; the default is an idle form without errors.
  const ItemFormState({
    this.isSubmitting = false,
    this.fieldErrors = const {},
    this.formError,
  });

  /// Whether a request is in flight.
  final bool isSubmitting;

  /// Server messages by form field (`quantity`, `acquiredOn`, `price`, `notes`).
  final Map<String, String> fieldErrors;

  /// Message for the whole form.
  final String? formError;

  /// Returns a copy without the server error of [field].
  ItemFormState withoutFieldError(String field) {
    if (!fieldErrors.containsKey(field)) return this;
    return ItemFormState(
      isSubmitting: isSubmitting,
      fieldErrors: {...fieldErrors}..remove(field),
      formError: formError,
    );
  }
}

/// Turns a failed save into form state.
///
/// The API names the price field `pricePaidMinor`; the form calls it `price`.
ItemFormState itemFormErrorState(ApiException error) {
  final fields = {
    for (final e in error.error.fieldErrors.entries)
      if (e.key == 'pricePaidMinor') 'price': e.value else e.key: e.value,
  };
  return ItemFormState(
    fieldErrors: error.statusCode == 400 ? fields : const {},
    formError: error.statusCode == 400 && fields.isNotEmpty
        ? null
        : error.message,
  );
}

/// Holds the state of the add/edit entry form and saves it.
final collectionItemFormProvider =
    NotifierProvider.autoDispose<CollectionItemFormViewModel, ItemFormState>(
      CollectionItemFormViewModel.new,
    );

/// Form logic of the add/edit entry dialog.
class CollectionItemFormViewModel extends Notifier<ItemFormState> {
  @override
  ItemFormState build() => const ItemFormState();

  /// Creates the entry, or replaces entry [itemId] when it is given.
  ///
  /// Returns whether it was saved; otherwise the reason is in [state].
  Future<bool> save(CollectionItemRequest request, {int? itemId}) async {
    if (state.isSubmitting) return false;
    final actions = ref.read(collectionActionsProvider);
    state = const ItemFormState(isSubmitting: true);
    try {
      if (itemId == null) {
        await actions.add(request);
      } else {
        await actions.update(itemId, request);
      }
      if (ref.mounted) state = const ItemFormState();
      return true;
    } on ApiException catch (e) {
      if (ref.mounted) state = itemFormErrorState(e);
      return false;
    }
  }

  /// Forgets the server's message for [field] once the user edits it.
  void clearFieldError(String field) => state = state.withoutFieldError(field);
}
