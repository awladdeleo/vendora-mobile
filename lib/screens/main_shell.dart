import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../state/account_provider.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/order_provider.dart';
import '../state/wishlist_provider.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'account/account_screen.dart';
import 'cart/cart_screen.dart';
import 'category/categories_screen.dart';
import 'home/home_screen.dart';
import 'store/stores_screen.dart';
import 'wishlist/wishlist_screen.dart';

enum ShellTab { home, categories, stores, cart, account }

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static MainShellState? of(BuildContext context) => context.findAncestorStateOfType<MainShellState>();

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  int _index = 0;
  late final AuthProvider _auth = context.read<AuthProvider>();
  bool? _wasLoggedIn;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_syncSession);
    // Defer the first sync: reset()/load() notify listeners, which is not
    // allowed while the widget tree is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncSession();
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_syncSession);
    super.dispose();
  }

  /// Loads or clears user data when the session changes.
  void _syncSession() {
    final now = _auth.isLoggedIn;
    if (now == _wasLoggedIn) return;
    _wasLoggedIn = now;
    final orders = context.read<OrderProvider>();
    final account = context.read<AccountProvider>();
    if (now) {
      orders.load(force: true);
      account.load(force: true);
    } else {
      orders.reset();
      account.reset();
    }
  }

  void goTo(ShellTab tab) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _index = tab.index);
  }

  @override
  Widget build(BuildContext context) {
    final multi = context.multiVendor;
    final cartCount = context.watch<CartProvider>().count;
    final wishCount = context.watch<WishlistProvider>().count;
    final unread = context.watch<AccountProvider>().unreadNotifications;

    final pages = [
      const HomeScreen(),
      const CategoriesScreen(),
      multi ? const StoresScreen() : const WishlistScreen(inTab: true),
      const CartScreen(),
      const AccountScreen(),
    ];

    final destinations = [
      (Icons.home_outlined, Icons.home_rounded, 'Home', 0),
      (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Categories', 0),
      multi
          ? (Icons.storefront_outlined, Icons.storefront_rounded, 'Stores', 0)
          : (Icons.favorite_border, Icons.favorite, 'Wishlist', wishCount),
      (Icons.shopping_cart_outlined, Icons.shopping_cart_rounded, 'Cart', cartCount),
      (Icons.person_outline, Icons.person_rounded, 'Account', unread),
    ];

    final body = IndexedStack(index: _index, children: pages);
    final wide = context.width >= 900;

    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: VendoraMark(size: 40)),
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: CountBadge(count: d.$4, child: Icon(d.$1)),
                  selectedIcon: CountBadge(count: d.$4, child: Icon(d.$2)),
                  label: Text(d.$3),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: CountBadge(count: d.$4, child: Icon(d.$1)),
              selectedIcon: CountBadge(count: d.$4, child: Icon(d.$2)),
              label: d.$3,
            ),
        ],
      ),
    );
  }
}
