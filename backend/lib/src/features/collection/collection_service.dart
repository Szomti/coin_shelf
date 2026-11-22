import 'package:shared/shared.dart';

import '../../core/http/api_exception.dart';
import '../coins/coin_repository.dart';
import 'collection_repository.dart';

/// Business rules of the user's collection.
class CollectionService {
  /// Creates the service. [today] is injectable so tests can fix the date.
  CollectionService(this._items, this._coins, {DateTime Function()? today})
    : _today = today ?? DateTime.now;

  final CollectionRepository _items;
  final CoinRepository _coins;
  final DateTime Function() _today;

  /// Lists the user's coins with totals; [params] are the query parameters of
  /// `GET /me/collection` (400 on invalid values).
  Future<Page<CollectionEntry>> list(int userId, Map<String, String> params) {
    final CoinQuery query;
    try {
      query = CoinQuery.fromQueryParameters(params, collection: true);
    } on CoinQueryException catch (e) {
      throw ValidationException(e.fieldErrors, 'Invalid query parameters');
    }
    return _items.search(userId, query);
  }

  /// Summary numbers of the user's collection.
  Future<CollectionStats> stats(int userId) => _items.stats(userId);

  /// The user's entries, optionally only for one coin.
  Future<List<CollectionItem>> items(int userId, {int? coinId}) =>
      _items.listItems(userId, coinId: coinId);

  /// Adds an entry. 400 when invalid, 404 when the coin does not exist.
  Future<CollectionItem> add(int userId, CollectionItemRequest request) async {
    await _validate(request);
    return _items.create(userId, request);
  }

  /// Replaces entry [id]. 404 if missing, 403 if it belongs to someone else,
  /// 400 when the new data is invalid.
  Future<CollectionItem> update(
    int userId,
    int id,
    CollectionItemRequest request,
  ) async {
    await _ownedItem(userId, id);
    await _validate(request);
    return _items.update(id, request);
  }

  /// Deletes entry [id] (404 if missing, 403 if not the user's).
  Future<void> remove(int userId, int id) async {
    await _ownedItem(userId, id);
    await _items.delete(id);
  }

  /// Loads the item and checks ownership.
  ///
  /// The item is fetched first, so a missing item is 404 for everybody and a
  /// foreign one is 403.
  Future<CollectionItem> _ownedItem(int userId, int id) async {
    final stored = await _items.findById(id);
    if (stored == null) {
      throw const NotFoundException('Collection item not found');
    }
    if (stored.userId != userId) {
      throw const ForbiddenException('This item belongs to another user');
    }
    return stored.item;
  }

  /// Format rules (shared with the app), then rules that need the database.
  Future<void> _validate(CollectionItemRequest r) async {
    final errors = <String, String>{
      ...r.typeErrors,
      if (r.coinId == null && !r.typeErrors.containsKey('coinId'))
        'coinId': 'Coin is required.',
    };
    if (!r.typeErrors.containsKey('quantity')) {
      final e = quantityError(r.quantity);
      if (e != null) errors['quantity'] = e;
    }
    if (!r.typeErrors.containsKey('pricePaidMinor')) {
      final e = priceMinorError(r.pricePaidMinor);
      if (e != null) errors['pricePaidMinor'] = e;
    }
    final notes = notesError(r.notes);
    if (notes != null) errors['notes'] = notes;
    if (errors.isNotEmpty) throw ValidationException(errors);

    final coin = await _coins.findById(r.coinId!);
    if (coin == null) throw const NotFoundException('Coin not found');

    final date = r.acquiredOn;
    if (date != null) {
      final now = _today();
      final today = DateTime.utc(now.year, now.month, now.day);
      if (date.isAfter(today)) {
        throw const ValidationException({
          'acquiredOn': 'Date cannot be in the future.',
        });
      }
      if (date.year < coin.minYear) {
        throw ValidationException({
          'acquiredOn': 'Coin was first minted in ${coin.minYear}.',
        });
      }
    }
  }
}
