/// In-memory limiter of login attempts per key (IP + email).
///
/// Allows [maxAttempts] attempts in any [window]; further ones are refused
/// until the oldest attempt leaves the window.
class LoginLimiter {
  /// Creates a limiter. [now] is injectable for tests.
  LoginLimiter({
    this.maxAttempts = 5,
    this.window = const Duration(minutes: 1),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Attempts allowed per [window].
  final int maxAttempts;

  /// Length of the sliding window.
  final Duration window;

  final DateTime Function() _now;
  final _attempts = <String, List<DateTime>>{};

  /// Records an attempt for [key].
  ///
  /// Returns `false` (and records nothing) when the limit is already used up.
  bool tryAcquire(String key) {
    final now = _now();
    _prune(now);
    final list = _attempts.putIfAbsent(key, () => []);
    if (list.length >= maxAttempts) return false;
    list.add(now);
    return true;
  }

  /// Forgets the attempts of [key] (after a successful login).
  void reset(String key) => _attempts.remove(key);

  /// Drops expired attempts so the map cannot grow without bound.
  void _prune(DateTime now) {
    _attempts.removeWhere((_, list) {
      list.removeWhere((t) => now.difference(t) >= window);
      return list.isEmpty;
    });
  }
}
