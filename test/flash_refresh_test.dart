import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/flash/flash_sale_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'fake_api.dart';

void main() {
  testWidgets('a flash sale added while the page is open shows up', (tester) async {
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
    await tester.runAsync(() async {
      await catalog.load();
      settings.applyConfig(catalog.store);
    });
    // the fixture's sales, made live for the test
    final now = DateTime.now();
    final live = [
      for (final f in (fixture('flash-sales')['data'] as List).cast<Map<String, dynamic>>())
        {...f, 'banner': '', 'starts_at': now.subtract(const Duration(days: 1)).toIso8601String(), 'ends_at': now.add(const Duration(days: 2)).toIso8601String()},
    ];
    fake.flashSales = live;
    await tester.runAsync(() => catalog.refreshFlashSales(force: true));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ShopRepository>.value(value: repo),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider(create: (_) => AuthProvider(repo, prefs)),
        ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
        ChangeNotifierProvider(create: (_) => CartProvider(repo, prefs)),
        ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
        ChangeNotifierProvider(create: (_) => AccountProvider(repo, prefs)),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const FlashSalesScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Midnight Mega Deal'), findsNothing);

    // the store adds a sale; a minute later the page asks again
    fake.flashSales = [
      ...live,
      {...live.first, 'id': 99, 'slug': 'midnight', 'title': 'Midnight Mega Deal'},
    ];
    await tester.runAsync(() => catalog.refreshFlashSales(force: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Midnight Mega Deal'), findsOneWidget);

    // the page itself asks every minute
    final asked = fake.requests.where((r) => r.url.path.endsWith('/flash-sales')).length;
    await tester.pump(const Duration(minutes: 1));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    expect(fake.requests.where((r) => r.url.path.endsWith('/flash-sales')).length, greaterThan(asked));
  });
}
