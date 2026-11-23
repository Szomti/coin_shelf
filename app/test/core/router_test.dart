import 'package:coin_shelf/src/core/auth/session_controller.dart';
import 'package:coin_shelf/src/core/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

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
      await pumpApp(tester, catalogApi([]));
      expect(find.text('Catalog'), findsWidgets);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Account'), findsNothing);
    });

    testWidgets('guest tapping My collection lands on sign in', (tester) async {
      await pumpApp(tester, catalogApi([]));
      await tester.tap(find.text('My collection'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsWidgets);
      expect(find.byType(NavigationRail), findsOneWidget);
    });

    testWidgets('signed-in user can open My collection', (tester) async {
      await pumpApp(tester, catalogApi([]), signedIn: true);
      expect(find.text('Account'), findsOneWidget);
      await tester.tap(find.text('My collection'));
      await tester.pumpAndSettle();
      expect(find.text('My collection'), findsWidgets);
      expect(find.text('Sign in'), findsNothing);
    });

    testWidgets('signing out while on a protected tab returns to login', (
      tester,
    ) async {
      final app = await pumpApp(tester, catalogApi([]), signedIn: true);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Series'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SearchBar), findsOneWidget, reason: 'series screen');

      await app.container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();

      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Account'), findsNothing);
    });

    testWidgets('uses the bottom bar on a narrow window', (tester) async {
      await pumpApp(tester, catalogApi([]), width: 400);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });
  });
}
