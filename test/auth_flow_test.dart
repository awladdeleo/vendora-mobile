import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/auth/login_screen.dart';
import 'package:vendora/screens/auth/register_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'fake_api.dart';

Future<(FakeApi, AuthProvider)> _pump(WidgetTester tester, Widget home, {bool googleLogin = false}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  late final FakeApi fake;
  await tester.runAsync(() async => fake = await FakeApi.create(googleLogin: googleLogin));
  final repo = fake.repo;
  final settings = SettingsProvider(prefs, repo);
  final catalog = CatalogProvider(repo);
  final auth = AuthProvider(repo, prefs);
  await tester.runAsync(() async {
    await catalog.load();
    settings.applyConfig(catalog.store);
  });
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<ShopRepository>.value(value: repo),
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: catalog),
      ChangeNotifierProvider(create: (_) => CartProvider(repo, prefs)),
      ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
      ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
      ChangeNotifierProvider(create: (_) => AccountProvider(repo, prefs)),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return (fake, auth);
}

/// lets the fake server answer, then redraws
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('sign in with e-mail and password; a wrong password shows under the field', (tester) async {
    final (_, auth) = await _pump(tester, const LoginScreen(popOnSuccess: false));
    await tester.enterText(find.byType(TextFormField).at(0), 'customer@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
    await tester.tap(find.text('Sign in').last);
    await _settle(tester);
    expect(auth.isLoggedIn, isFalse);
    expect(find.text('These credentials do not match our records.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign in').last);
    await _settle(tester);
    expect(auth.isLoggedIn, isTrue);
  });

  testWidgets('sign in with a phone code', (tester) async {
    final (fake, auth) = await _pump(tester, const LoginScreen(popOnSuccess: false));
    await tester.tap(find.text('Phone code'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).last, '1712345678');
    await tester.tap(find.text('Send code'));
    await _settle(tester);
    expect(fake.sentCodes, ['+8801712345678']);
    expect(find.text('Verify & sign in'), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);

    // a wrong code: the server's message under the code field
    await tester.enterText(find.byType(TextFormField).last, '000000');
    await _settle(tester);
    expect(auth.isLoggedIn, isFalse);
    expect(find.text('That code is not right. 4 tries left.'), findsOneWidget);

    // the right code signs in as soon as the 6th digit is typed
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await _settle(tester);
    expect(auth.isLoggedIn, isTrue);
  });

  testWidgets('sign in with Google through the store\'s page', (tester) async {
    final (fake, auth) = await _pump(tester, const LoginScreen(popOnSuccess: false), googleLogin: true);
    Future<void> tapGoogle() async {
      await tester.ensureVisible(find.text('Google'));
      await tester.tap(find.text('Google'));
      await _settle(tester);
    }

    // closed the browser: nothing happens
    await tapGoogle();
    expect(auth.isLoggedIn, isFalse);
    expect(find.byType(SnackBar), findsNothing);

    // refused: the server's message
    fake.browser = (_) => Uri.parse('com.vendora.vendora://auth?error=This%20account%20is%20blocked.');
    await tapGoogle();
    expect(auth.isLoggedIn, isFalse);
    expect(find.text('This account is blocked.'), findsOneWidget);

    late Uri opened;
    fake.browser = (page) {
      opened = page;
      return Uri.parse('com.vendora.vendora://auth?code=one-time');
    };
    await tapGoogle();
    expect(auth.isLoggedIn, isTrue);
    expect('${opened.origin}${opened.path}', 'http://shop.test/login/google');
    final sent = jsonDecode(fake.requests.lastWhere((r) => r.url.path.endsWith('auth/social')).body) as Map;
    expect(sent['code'], 'one-time');
    expect(opened.queryParameters['app_challenge'],
        base64UrlEncode(sha256.convert(ascii.encode(sent['verifier'] as String)).bytes).replaceAll('=', ''));
  });

  testWidgets('sign in with Facebook the same way', (tester) async {
    final (fake, auth) = await _pump(tester, const LoginScreen(popOnSuccess: false), googleLogin: true);
    late Uri opened;
    fake.browser = (page) {
      opened = page;
      return Uri.parse('com.vendora.vendora://auth?code=one-time');
    };
    await tester.ensureVisible(find.text('Facebook'));
    await tester.tap(find.text('Facebook'));
    await _settle(tester);
    expect(auth.isLoggedIn, isTrue);
    expect(opened.path, '/login/facebook');
  });

  testWidgets('sign up; an e-mail already used shows under the field', (tester) async {
    final (_, auth) = await _pump(tester, const RegisterScreen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Shopper');
    await tester.enterText(fields.at(1), 'taken@example.com');
    await tester.enterText(fields.at(2), '01712345678');
    await tester.enterText(fields.at(3), 'secret123');
    await tester.enterText(fields.at(4), 'secret123');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await _settle(tester);
    expect(auth.isLoggedIn, isFalse);
    expect(find.text('An account with this e-mail already exists.'), findsOneWidget);

    await tester.enterText(fields.at(1), 'new@example.com');
    await tester.tap(find.text('Create account').last);
    await _settle(tester);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.user!.email, 'new@example.com');
  });
}
