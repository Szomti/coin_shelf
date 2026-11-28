import 'dart:convert';

import 'package:coin_shelf/src/core/auth/session_controller.dart';
import 'package:coin_shelf/src/core/ui/coin_shelf_logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> fill(WidgetTester tester, Map<String, String> values) async {
  for (final entry in values.entries) {
    await tester.enterText(field(entry.key), entry.value);
  }
}

Future<void> tapSubmit(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

Map<String, Object?> body(http.Request request) =>
    (jsonDecode(request.body) as Map).cast<String, Object?>();

FakeApi loginOk() => authApi((request) async => jsonResponse(authJson()));

void main() {
  group('Sign in', () {
    testWidgets('shows the logo on the form card', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/login');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(Card),
          matching: find.byType(CoinShelfLogo),
        ),
        findsOneWidget,
      );
    });

    testWidgets('empty form shows messages at the fields and sends nothing', (
      tester,
    ) async {
      final api = loginOk();
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await tapSubmit(tester, 'Sign in');

      expect(find.text('Email is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);
      expect(api.to('/auth/login'), isEmpty);
    });

    testWidgets('a malformed email is reported while typing', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'not-an-email'});
      await tester.pump();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
    });

    testWidgets('signs in, shows a welcome message and opens My collection', (
      tester,
    ) async {
      final api = loginOk();
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': ' a@b.pl ', 'Password': 'secret123'});
      await tapSubmit(tester, 'Sign in');

      expect(body(api.to('/auth/login').single), {
        'email': 'a@b.pl',
        'password': 'secret123',
      });
      expect(app.container.read(sessionProvider)?.token, 'jwt');
      expect(app.location, '/collection');
      expect(find.text('Welcome, Ada'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
    });

    testWidgets('returns to the page the guest wanted to open', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/series');
      await tester.pumpAndSettle();
      // The guest stays in the Series tab and is invited to sign in there.
      expect(app.location, '/series');
      expect(
        find.text('Sign in to track your progress in each series'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(app.location, '/login?from=%2Fseries');

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});
      await tapSubmit(tester, 'Sign in');

      expect(app.location, '/series');
    });

    testWidgets('wrong credentials show the server message under the form', (
      tester,
    ) async {
      final api = authApi(
        (_) async =>
            jsonResponse({'message': 'Invalid email or password'}, 401),
      );
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'wrong-pass1'});
      await tapSubmit(tester, 'Sign in');

      expect(find.text('Invalid email or password'), findsOneWidget);
      expect(app.location, '/login');
      expect(app.container.read(sessionProvider), isNull);
      // The button works again.
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in'))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('too many attempts is explained', (tester) async {
      final api = authApi(
        (_) async => jsonResponse({'message': 'Too many requests'}, 429),
      );
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});
      await tapSubmit(tester, 'Sign in');

      expect(find.text('Too many attempts, try again later'), findsOneWidget);
    });

    testWidgets('an unreachable server is explained', (tester) async {
      final api = authApi((_) async => throw http.ClientException('down'));
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});
      await tapSubmit(tester, 'Sign in');

      expect(find.text("Can't reach the server"), findsOneWidget);
    });

    testWidgets('server field errors appear at the field and clear on edit', (
      tester,
    ) async {
      final api = authApi(
        (_) async => jsonResponse({
          'message': 'Validation failed',
          'fieldErrors': {'email': 'Email looks wrong to the server.'},
        }, 400),
      );
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});
      await tapSubmit(tester, 'Sign in');
      expect(find.text('Email looks wrong to the server.'), findsOneWidget);
      expect(find.text('Validation failed'), findsNothing);

      await fill(tester, {'Email': 'a@b.pl '});
      await tester.pump();
      expect(find.text('Email looks wrong to the server.'), findsNothing);
    });

    testWidgets('shows progress and ignores a second tap while waiting', (
      tester,
    ) async {
      final api = authApi((request) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return jsonResponse(authJson());
      });
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();
      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});

      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(api.to('/auth/login'), hasLength(1));
    });

    testWidgets('Enter in the password field submits the form', (tester) async {
      final api = loginOk();
      final app = await pumpApp(tester, api);
      app.go('/login');
      await tester.pumpAndSettle();

      await fill(tester, {'Email': 'a@b.pl', 'Password': 'secret123'});
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(api.to('/auth/login'), hasLength(1));
    });

    testWidgets('the eye button shows and hides the password', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/login');
      await tester.pumpAndSettle();

      bool obscured() => tester
          .widget<TextField>(
            find.descendant(
              of: field('Password'),
              matching: find.byType(TextField),
            ),
          )
          .obscureText;

      expect(obscured(), isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(obscured(), isFalse);
      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(obscured(), isTrue);
    });

    testWidgets('the form is at most 480dp wide on a large window', (
      tester,
    ) async {
      final app = await pumpApp(tester, loginOk(), width: 1600);
      app.go('/login');
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.byType(Card).first).width,
        lessThanOrEqualTo(480),
      );
    });

    testWidgets('fits a phone at 200% text without overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await pumpApp(tester, loginOk(), width: 360, height: 640);
      app.go('/login');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Sign in'), findsWidgets);
    });
  });

  group('Register', () {
    testWidgets('shows the password rules before any error', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/register');
      await tester.pumpAndSettle();

      expect(
        find.text('At least 8 characters, with a letter and a digit'),
        findsOneWidget,
      );
    });

    testWidgets('validates every field with the shared rules', (tester) async {
      final api = loginOk();
      final app = await pumpApp(tester, api);
      app.go('/register');
      await tester.pumpAndSettle();

      await tapSubmit(tester, 'Create account');
      expect(find.text('Name is required.'), findsOneWidget);
      expect(find.text('Email is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);

      await fill(tester, {
        'Name': 'A',
        'Email': 'a@b.pl',
        'Password': 'short',
        'Repeat password': 'other',
      });
      await tapSubmit(tester, 'Create account');
      expect(find.text('Name must be 2–40 characters.'), findsOneWidget);
      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match.'), findsOneWidget);

      await fill(tester, {'Password': 'longenough'});
      await tester.pump();
      expect(
        find.text('Password must contain a letter and a digit.'),
        findsOneWidget,
      );
      expect(api.to('/auth/register'), isEmpty);
    });

    testWidgets('registers, signs in and welcomes the user', (tester) async {
      final api = loginOk();
      final app = await pumpApp(tester, api);
      app.go('/register');
      await tester.pumpAndSettle();

      await fill(tester, {
        'Name': ' Ada ',
        'Email': 'a@b.pl',
        'Password': 'secret123',
        'Repeat password': 'secret123',
      });
      await tapSubmit(tester, 'Create account');

      expect(body(api.to('/auth/register').single), {
        'email': 'a@b.pl',
        'password': 'secret123',
        'displayName': 'Ada',
      });
      expect(app.container.read(sessionProvider)?.user.displayName, 'Ada');
      expect(app.location, '/collection');
      expect(find.text('Welcome, Ada'), findsOneWidget);
    });

    testWidgets('a taken email is reported at the email field', (tester) async {
      final api = authApi(
        (_) async =>
            jsonResponse({'message': 'Email is already registered'}, 409),
      );
      final app = await pumpApp(tester, api);
      app.go('/register');
      await tester.pumpAndSettle();

      await fill(tester, {
        'Name': 'Ada',
        'Email': 'a@b.pl',
        'Password': 'secret123',
        'Repeat password': 'secret123',
      });
      await tapSubmit(tester, 'Create account');

      expect(find.text('Email is already registered'), findsOneWidget);
      expect(app.location, '/register');
      expect(app.container.read(sessionProvider), isNull);

      await fill(tester, {'Email': 'other@b.pl'});
      await tester.pump();
      expect(find.text('Email is already registered'), findsNothing);
    });

    testWidgets('links between the forms keep the return path', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/login?from=%2Fseries');
      await tester.pumpAndSettle();

      await tester.tap(find.text("Don't have an account? Register"));
      await tester.pumpAndSettle();
      expect(app.location, '/register?from=%2Fseries');

      await tester.tap(find.text('Already have an account? Sign in'));
      await tester.pumpAndSettle();
      expect(app.location, '/login?from=%2Fseries');
    });

    testWidgets('fits a phone at 200% text without overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await pumpApp(tester, loginOk(), width: 360, height: 640);
      app.go('/register');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('Account', () {
    FakeApi meApi({int status = 200}) => authApi(
      (request) async => status == 200
          ? jsonResponse(authJson()['user']!)
          : jsonResponse({'message': 'Unauthorized'}, status),
    );

    testWidgets('shows the user and checks the token with the server', (
      tester,
    ) async {
      final api = meApi();
      await pumpApp(tester, api, signedIn: true);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();

      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('a@b.pl'), findsOneWidget);
      expect(api.to('/auth/me').single.headers['Authorization'], 'Bearer t');
    });

    testWidgets('name and email can be selected', (tester) async {
      await pumpApp(tester, meApi(), signedIn: true);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();

      expect(find.byType(SelectionArea), findsOneWidget);
    });

    testWidgets('Sign out clears the session and returns to the catalog', (
      tester,
    ) async {
      final app = await pumpApp(tester, meApi(), signedIn: true);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(app.container.read(sessionProvider), isNull);
      expect(app.location, '/');
      expect(find.text('Signed out'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(
        app.container.read(sharedPreferencesProvider).getString('auth.token'),
        isNull,
      );
    });

    testWidgets('a rejected token signs the user out', (tester) async {
      final app = await pumpApp(tester, meApi(status: 401), signedIn: true);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();

      expect(app.container.read(sessionProvider), isNull);
      expect(app.location, startsWith('/login'));
    });

    testWidgets('a guest opening /account is sent to sign in', (tester) async {
      final app = await pumpApp(tester, loginOk());
      app.go('/account');
      await tester.pumpAndSettle();

      expect(app.location, '/login?from=%2Faccount');
    });
  });
}
