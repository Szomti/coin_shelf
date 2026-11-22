import 'package:coin_shelf/src/core/auth/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _response = AuthResponse(
  token: 'jwt',
  user: User(id: 1, email: 'a@b.pl', displayName: 'Ada'),
);

Future<ProviderContainer> containerWith(Map<String, Object> stored) async {
  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('starts as a guest with empty storage', () async {
    final container = await containerWith({});
    expect(container.read(sessionProvider), isNull);
  });

  test('signIn stores the session and survives a restart', () async {
    final container = await containerWith({});
    await container.read(sessionProvider.notifier).signIn(_response);

    final session = container.read(sessionProvider)!;
    expect(session.token, 'jwt');
    expect(session.user.displayName, 'Ada');

    // New container over the same preferences simulates an app restart.
    final prefs = container.read(sharedPreferencesProvider);
    final restarted = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restarted.dispose);
    expect(restarted.read(sessionProvider)?.user.email, 'a@b.pl');
  });

  test('signOut clears memory and storage', () async {
    final container = await containerWith({});
    final controller = container.read(sessionProvider.notifier);
    await controller.signIn(_response);
    await controller.signOut();

    expect(container.read(sessionProvider), isNull);
    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getString('auth.token'), isNull);
    expect(prefs.getString('auth.user'), isNull);
  });

  test('corrupted stored user is treated as signed out', () async {
    final container = await containerWith({
      'auth.token': 'jwt',
      'auth.user': 'not json',
    });
    expect(container.read(sessionProvider), isNull);
  });
}
