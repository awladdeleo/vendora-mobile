import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/shop/product_list_screen.dart';
import 'package:vendora/screens/store/stores_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'fake_api.dart';

Future<FakeApi> _pump(WidgetTester tester, Widget home) async {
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
    child: MaterialApp(theme: AppTheme.light(), home: home),
  ));
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
  await tester.pump(const Duration(milliseconds: 100));
  return fake;
}

/// pulls the page down from the top and lets the server answer
Future<void> _pullDown(WidgetTester tester, Finder list) async {
  await tester.fling(list, const Offset(0, 400), 1500);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
  await tester.pump(const Duration(seconds: 1));
}

int _asked(FakeApi fake, String path) => fake.requests.where((r) => r.url.path.endsWith(path)).length;

void main() {
  testWidgets('pulling the shop page down loads its products again', (tester) async {
    final fake = await _pump(tester, const ProductListScreen(query: ProductQuery(title: 'Shop')));
    final before = _asked(fake, '/products');
    expect(find.byType(RefreshIndicator), findsOneWidget);
    await _pullDown(tester, find.byType(CustomScrollView));
    expect(_asked(fake, '/products'), greaterThan(before));
  });

  testWidgets('pulling the stores page down loads the store again', (tester) async {
    final fake = await _pump(tester, const StoresScreen());
    final before = _asked(fake, '/vendors');
    await _pullDown(tester, find.byType(ListView).first);
    expect(_asked(fake, '/vendors'), greaterThan(before));
  });
}
