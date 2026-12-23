import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/auth/login_screen.dart';
import 'package:vendora/screens/home/home_screen.dart';
import 'package:vendora/screens/main_shell.dart';
import 'package:vendora/screens/shop/product_list_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';
import 'package:vendora/widgets/common.dart';

import 'fake_api.dart';

Future<CatalogProvider> _pump(WidgetTester tester, Widget home) async {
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
      ChangeNotifierProvider(create: (_) => AuthProvider(repo, prefs)),
      ChangeNotifierProvider.value(value: catalog),
      ChangeNotifierProvider(create: (_) => CartProvider(repo, prefs)),
      ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
      ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
      ChangeNotifierProvider(create: (_) => AccountProvider(repo, prefs)),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return catalog;
}

bool _showsImage(String url) => find.byWidgetPredicate((w) => w is AppImage && w.url == url).evaluate().isNotEmpty;

void main() {
  testWidgets('a tap on the header logo goes home from a tab and from pages over it', (tester) async {
    await _pump(tester, const MainShell());
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    MainShell.current!.goTo(ShellTab.shop);
    await settle();
    for (var i = 0; i < 2; i++) {
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
        MaterialPageRoute(builder: (_) => ProductListScreen(query: ProductQuery(title: 'Page $i', vendorId: 1))),
      );
      await settle();
    }
    expect(find.byType(HomeScreen).hitTestable(), findsNothing);

    await tester.tapAt(const Offset(80, 24));
    await settle();
    expect(find.text('Page 1'), findsNothing);
    expect(find.byType(HomeScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('the home page has no menu or back button after another page was open', (tester) async {
    final catalog = await _pump(tester, const HomeScreen());
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    // open a page; the home page redraws underneath it (the catalog refreshes)
    Navigator.of(tester.element(find.byType(HomeScreen))).push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('other'))));
    await tester.pumpAndSettle();
    await tester.runAsync(() => catalog.load());
    await tester.pump();
    Navigator.of(tester.element(find.text('other'))).pop();
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('home has no menu or back button when it replaces the flash screen', (tester) async {
    // the flash screen opens home with pushReplacement, as the app does
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).pushReplacement(
            PageRouteBuilder(transitionDuration: const Duration(milliseconds: 250), pageBuilder: (_, _, _) => const HomeScreen()),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('home has no menu or back button after signing in from the landing page', (tester) async {
    // the landing page's "Sign in": home replaces it and the sign-in page opens on top, in one go
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () {
            final nav = Navigator.of(context);
            nav.pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
            nav.push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('sign in page'))));
          },
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('sign in page'))).pop();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('shop, category and brand pages show their banner', (tester) async {
    final catalog = await _pump(tester, const ProductListScreen(query: ProductQuery(title: 'Shop')));
    final shop = catalog.store.shopBanner!;
    expect(shop.image, endsWith('/frontend/images/shop/banner1.jpg'));
    expect(_showsImage(shop.image), isTrue);

    final c = catalog.c;
    final withBanner = c.categories.firstWhere((x) => x.banner.isNotEmpty);
    await tester.pumpWidget(Container());
    await _pump(tester, ProductListScreen(query: ProductQuery(title: withBanner.name, categoryId: withBanner.id)));
    expect(_showsImage(withBanner.banner), isTrue);

    final brand = c.brands.firstWhere((b) => b.banner.isNotEmpty);
    await tester.pumpWidget(Container());
    await _pump(tester, ProductListScreen(query: ProductQuery(title: brand.name, brandId: brand.id)));
    expect(_showsImage(brand.banner), isTrue);

    // a search has no banner
    await tester.pumpWidget(Container());
    await _pump(tester, const ProductListScreen(query: ProductQuery(title: 'Search', text: 'phone')));
    expect(_showsImage(shop.image), isFalse);
  });

  testWidgets('masonry banners are all on the home page, none scrolled out sideways', (tester) async {
    final catalog = await _pump(tester, const HomeScreen());
    final masonry = catalog.c.sections.where((s) => s.type == 'masonry').toList();
    expect(masonry, isNotEmpty);
    final grid = masonry.last.banners;
    expect(grid, hasLength(4));

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byWidgetPredicate((w) => w is AppImage && w.url == grid.last.image), 400, scrollable: list);
    await tester.pumpAndSettle();
    // the last two small banners sit side by side, inside the screen
    final a = tester.getRect(find.byWidgetPredicate((w) => w is AppImage && w.url == grid[2].image));
    final b = tester.getRect(find.byWidgetPredicate((w) => w is AppImage && w.url == grid[3].image));
    expect(a.top, closeTo(b.top, 0.5));
    expect(b.right, lessThanOrEqualTo(390));
    // the first banner spans the width
    final first = find.byWidgetPredicate((w) => w is AppImage && w.url == grid.first.image);
    await tester.scrollUntilVisible(first, -200, scrollable: list);
    expect(tester.getRect(first).width, closeTo(390 - 32, 1));
  });

  testWidgets('sign-in shows Google and Facebook; the logo has no store name', (tester) async {
    await _pump(tester, const LoginScreen(popOnSuccess: false));
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
    expect(find.text('Vendora'), findsNothing);
    await tester.ensureVisible(find.text('Google'));
    await tester.tap(find.text('Google'));
    await tester.pump();
    expect(find.textContaining('coming soon'), findsOneWidget);
  });
}
