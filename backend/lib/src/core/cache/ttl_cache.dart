/// In-memory cache whose entries expire after [ttl] and which keeps at most
/// [maxEntries] values (the least recently used one is evicted first).
class TtlCache<K, V> {
  /// Creates a cache. [now] is injectable so tests can move the clock.
  TtlCache({required this.ttl, this.maxEntries = 500, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// How long an entry stays valid.
  final Duration ttl;

  /// Upper bound of stored entries.
  final int maxEntries;

  final DateTime Function() _now;

  // Map literals keep insertion order: first key = least recently used.
  final _entries = <K, ({V value, DateTime expiresAt})>{};

  /// Number of stored entries (including expired ones not yet removed).
  int get length => _entries.length;

  /// Returns the cached value or `null` when missing or expired.
  V? get(K key) {
    final entry = _entries.remove(key);
    if (entry == null) return null;
    if (!entry.expiresAt.isAfter(_now())) return null;
    _entries[key] = entry; // re-insert: now the most recently used
    return entry.value;
  }

  /// Stores [value] under [key], evicting the least recently used entry when
  /// the cache is full.
  void set(K key, V value) {
    _entries.remove(key);
    _entries[key] = (value: value, expiresAt: _now().add(ttl));
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  /// Returns the cached value for [key] or computes, stores and returns it.
  ///
  /// Failed computations are not cached.
  Future<V> getOrLoad(K key, Future<V> Function() load) async {
    final cached = get(key);
    if (cached != null) return cached;
    final value = await load();
    set(key, value);
    return value;
  }

  /// Removes every entry.
  void clear() => _entries.clear();
}
