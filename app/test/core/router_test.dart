import 'package:coin_shelf/src/app.dart';
import 'package:coin_shelf/src/core/auth/session_controller.dart';
import 'package:coin_shelf/src/core/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  bool signedIn = false,
  double width = 1000,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  if (signedIn) {
    await container
        .read(sessionProvider.notifier)
        .signIn(
          const AuthResponse(
            token: 't',
            user: User(id: 1, email: 'a@b.pl', displayName: 'Ada'),
          ),
        );
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const App()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  group('redirectFor', () {
    test('sends guests from protected paths to login with from', () {
      expect(
        redirectFor(signedIn: false, location: Uri.parse('/collection')),
        '/login?from=%2Fcollection',
      );
      expect(
        redirectFor(signedIn: false, location: Uri.parse('/series?x=1')),
        '/login?from=%2Fseries%3Fx%3D1',
      );
      expect(
        redirectFor(signedIn: false, location: Uri.parse('/account')),
        startsWith('/login'),
      );
    });

    test('lets guests see public paths', () {
      for (final p in ['/', '/coins/5', '/login', '/register']) {
        expect(redirectFor(signedIn: false, location: Uri.parse(p)), isNull);
      }
    });

    test('lets signed-in users see protected paths', () {
      expect(
        redirectFor(signedIn: true, location: Uri.parse('/collection')),
        isNull,
      );
    });

    test('sends signed-in users away from login to a safe from', () {
      expect(
        redirectFor(signedIn: true, location: Uri.parse('/login?from=/series')),
        '/series',
      );
      expect(
        redirectFor(signedIn: true, location: Uri.parse('/login')),
        '/collection',
      );
      expect(
        redirectFor(
          signedIn: true,
          location: Uri.parse('/register?from=//evil.com'),
        ),
        '/collection',
      );
      expect(
        redirectFor(
          signedIn: true,
          location: Uri.parse('/login?from=https://evil.com'),
        ),
        '/collection',
      );
    });
  });

  group('App', () {
    testWidgets('guest starts on the catalog with a Sign in tab', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.text('Catalog'), findsWidgets);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Account'), findsNothing);
    });

    testWidgets('guest tapping My collection lands on sign in', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('My collection'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsWidgets);
      expect(find.byType(NavigationRail), findsOneWidget);
    });

    testWidgets('signed-in user can open My collection', (tester) async {
      await pumpApp(tester, signedIn: true);
      expect(find.text('Account'), findsOneWidget);
      await tester.tap(find.text('My collection'));
      await tester.pumpAndSettle();
      expect(find.text('My collection'), findsWidgets);
      expect(find.text('Sign in'), findsNothing);
    });

    testWidgets('signing out while on a protected tab returns to login', (
      tester,
    ) async {
      final container = await pumpApp(tester, signedIn: true);
      await tester.tap(find.text('Series'));
      await tester.pumpAndSettle();

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();

      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Account'), findsNothing);
    });

    testWidgets('uses the bottom bar on a narrow window', (tester) async {
      await pumpApp(tester, width: 400);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });
  });
}
