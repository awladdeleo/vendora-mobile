import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/checkout/checkout_screen.dart';
import 'package:vendora/screens/checkout/choose_payment_screen.dart';
import 'package:vendora/screens/checkout/order_success_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'fake_api.dart';

void main() {
  testWidgets('checkout goes to the payment step, and only that places the order', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late final FakeApi fake;
    await tester.runAsync(() async => fake = await FakeApi.create());
    final repo = fake.repo;
    final settings = SettingsProvider(prefs, repo);
    final catalog = CatalogProvider(repo);
    final cart = CartProvider(repo, prefs);
    final auth = AuthProvider(repo, prefs);
    final account = AccountProvider(repo, prefs);
    await tester.runAsync(() async {
      await catalog.load();
      settings.applyConfig(catalog.store);
      await auth.login('customer@example.com', 'secret123');
      await account.load();
    });
    account.addresses = [
      ...account.addresses,
      const Address(id: '77', label: 'Office', name: '', phone: '01800000000', line1: 'Second Street 9', area: '', city: '', zip: '1212', country: 'Bangladesh'),
    ];
    cart.add(catalog.c.products.firstWhere((p) => p.options.isEmpty));

    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    bool ordered() => fake.requests.any((r) => r.method == 'POST' && r.url.path.endsWith('/checkout'));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ShopRepository>.value(value: repo),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
        ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
        ChangeNotifierProvider.value(value: account),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const CheckoutScreen()),
    ));
    await settle();

    await tester.tap(find.text('Continue to payment'));
    await settle();
    expect(find.byType(ChoosePaymentScreen), findsOneWidget);
    expect(ordered(), isFalse);

    // the address can be changed here too, and checkout follows
    expect(find.textContaining('Second Street 9'), findsNothing);
    await tester.ensureVisible(find.text('Change'));
    await settle();
    await tester.tap(find.text('Change'));
    await settle();
    await tester.tap(find.textContaining('Second Street 9'));
    await settle();
    expect(find.byType(ChoosePaymentScreen), findsOneWidget);
    expect(find.textContaining('Second Street 9'), findsOneWidget);
    Navigator.of(tester.element(find.byType(ChoosePaymentScreen))).pop();
    await settle();
    expect(find.textContaining('Second Street 9'), findsOneWidget);
    await tester.tap(find.text('Continue to payment'));
    await settle();
    expect(find.textContaining('Second Street 9'), findsOneWidget);

    await tester.tap(find.textContaining('Place order'));
    await settle();
    expect(ordered(), isTrue);
    expect(fake.requests.firstWhere((r) => r.method == 'POST' && r.url.path.endsWith('/checkout')).body, contains('77'));
    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(cart.items, isEmpty);
  });

  test('single-vendor mode: the one group shows the whole order', () async {
    SharedPreferences.setMockInitialValues({});
    final fake = await FakeApi.create();
    final catalog = CatalogProvider(fake.repo);
    await catalog.load();
    final cart = CartProvider(fake.repo, await SharedPreferences.getInstance());
    catalog.c.products.where((p) => p.options.isEmpty).take(3).forEach(cart.add);
    expect(cart.groups(multiVendor: false).keys, [0]);
    expect(cart.storeTotals(0).subtotal, closeTo(cart.selectedSubtotal, 0.001));
    final q = await cart.refreshQuote();
    expect(cart.storeTotals(0), (subtotal: q!.subtotal, shipping: q.shipping));
  });

  test('an address without a name shows only its phone', () {
    Address a(String name, String phone) =>
        Address(id: '1', label: 'Home', name: name, phone: phone, line1: '', area: '', city: '', zip: '', country: '');
    expect(a('', '01700000000').contact, '01700000000');
    expect(a('Rahim', '01700000000').contact, 'Rahim · 01700000000');
    expect(a('', '').contact, '');
  });

  test('a quote adds up the subtotal and delivery of each store', () {
    Map<String, dynamic> line(int vendor, num subtotal, num shipping) => {
      'subtotal': subtotal,
      'shipping': shipping,
      'vendor': {'id': vendor},
    };
    final q = CartQuote.fromJson({
      'items': [line(1, 100, 60), line(2, 50, 0), line(1, 200.5, 40)],
      'totals': {},
    });
    expect(q.stores, {1: (subtotal: 300.5, shipping: 100.0), 2: (subtotal: 50.0, shipping: 0.0)});
    expect(CartQuote.fromJson({'items': [{'subtotal': 5, 'shipping': 1, 'vendor': null}], 'totals': {}}).stores, isEmpty);
  });
}
