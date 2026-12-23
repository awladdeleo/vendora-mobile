import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/push.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../state/catalog_provider.dart';
import '../state/account_provider.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/order_provider.dart';
import '../state/settings_provider.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'account/account_screen.dart';
import 'account/notifications_screen.dart';
import 'account/open_notification.dart';
import 'cart/cart_screen.dart';
import 'category/categories_screen.dart';
import 'home/home_screen.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/flash_button.dart';
import 'shop/product_list_screen.dart';

enum ShellTab { home, categories, shop, cart, account }

List<BottomItem> _bottomItems(int cartCount) => [
  (
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: 'Home',
    badge: 0,
  ),
  (
    icon: Icons.grid_view_outlined,
    activeIcon: Icons.grid_view_rounded,
    label: 'Categories',
    badge: 0,
  ),
  (
    icon: Icons.storefront_outlined,
    activeIcon: Icons.storefront_rounded,
    label: 'Shop',
    badge: 0,
  ),
  (
    icon: Icons.shopping_cart_outlined,
    activeIcon: Icons.shopping_cart_rounded,
    label: 'Cart',
    badge: cartCount,
  ),
  (
    icon: Icons.person_outline,
    activeIcon: Icons.person_rounded,
    label: 'Account',
    badge: 0,
  ),
];

/// The same bottom bar on a page opened over the tabs: a tap goes back to that tab.
class ShellBottomBar extends StatelessWidget {
  final ShellTab tab;
  const ShellBottomBar({super.key, required this.tab});
  @override
  Widget build(BuildContext context) => AppBottomBar(
    items: _bottomItems(context.watch<CartProvider>().count),
    index: tab.index,
    onTap: (i) => MainShell.current?.goTo(ShellTab.values[i]),
  );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static MainShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainShellState>();

  /// The shell underneath, for pages opened on top of it.
  static MainShellState? current;

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const _pollEvery = Duration(seconds: 15);
  Timer? _poll;
  bool _checking = false;
  late final SettingsProvider _settings = context.read<SettingsProvider>();
  late bool _pushOn = _settings.pushNotifications;
  final List<StreamSubscription<Object>> _push = [];
  int _index = 0;
  late final AuthProvider _auth = context.read<AuthProvider>();
  bool? _wasLoggedIn;

  @override
  void initState() {
    super.initState();
    MainShell.current = this;
    _auth.addListener(_syncSession);
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
    _settings.addListener(_syncPush);
    _push.addAll([
      Push.newToken.listen((_) => _sendToken()),
      Push.arrived.listen((_) => _checkNotifications()),
      Push.tapped.listen(_openPush),
    ]);
    // Defer the first sync: reset()/load() notify listeners, which is not
    // allowed while the widget tree is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncSession();
      Push.openedApp().then((data) {
        if (data != null) _openPush(data);
      });
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_syncSession);
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _settings.removeListener(_syncPush);
    for (final s in _push) {
      s.cancel();
    }
    if (MainShell.current == this) MainShell.current = null;
    super.dispose();
  }

  /// Tells the server where to push, or to stop (the switch in Settings).
  Future<void> _sendToken() async {
    if (!_auth.isLoggedIn) return;
    final repo = context.read<ShopRepository>();
    final token = _settings.pushNotifications ? await Push.token() : null;
    if (_settings.pushNotifications && token == null) return;
    try {
      await repo.setDeviceToken(token);
    } on ApiException {
      // tried again at the next start
    }
  }

  void _syncPush() {
    if (_pushOn == _settings.pushNotifications) return;
    _pushOn = _settings.pushNotifications;
    _sendToken();
  }

  /// A tapped push leads where the same notification in the list does.
  Future<void> _openPush(Map<String, dynamic> data) async {
    if (!mounted || !_auth.isLoggedIn) return;
    final account = context.read<AccountProvider>();
    final pushed = AppNotification.fromJson({
      'type': data['event'],
      'url': data['url'],
    });
    context.push(notificationPage(pushed) ?? const NotificationsScreen());
    await account.refreshNotifications();
    for (final n in [...account.notifications]) {
      if (!n.read && n.event == pushed.event && n.url == pushed.url) {
        account.markRead(n);
      }
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollEvery, (_) => _checkNotifications());
  }

  /// Nothing is asked for while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkNotifications();
      // the home page's flash sale too: one may have started meanwhile
      context.read<CatalogProvider>().refreshFlashSales();
      _startPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _poll?.cancel();
    }
  }

  Future<void> _checkNotifications() async {
    if (_checking || !_auth.isLoggedIn) return;
    _checking = true;
    final added = await context.read<AccountProvider>().refreshNotifications();
    _checking = false;
    if (!mounted || added.isEmpty) return;
    // an order moved: the order pages show the new status too
    if (added.any((n) => n.type == NotificationType.order)) {
      context.read<OrderProvider>().load(force: true);
    }
    context.snack(
      added.length == 1
          ? added.first.title
          : '${added.length} new notifications',
      action: SnackBarAction(
        label: 'View',
        textColor: Colors.white,
        onPressed: () {
          if (!mounted) return;
          final page = added.length == 1 ? notificationPage(added.first) : null;
          if (page != null) {
            context.read<AccountProvider>().markRead(added.first);
          }
          context.push(page ?? const NotificationsScreen());
        },
      ),
    );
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
      _sendToken();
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
    final cartCount = context.watch<CartProvider>().count;

    final pages = [
      const HomeScreen(),
      const CategoriesScreen(),
      const ProductListScreen(query: ProductQuery(title: 'Shop')),
      const CartScreen(),
      const AccountScreen(),
    ];

    final items = _bottomItems(cartCount);

    final body = Stack(
      children: [
        Positioned.fill(
          child: IndexedStack(index: _index, children: pages),
        ),
        // starts bottom right, just above the bottom bar (and the cart's checkout bar)
        Positioned.fill(
          child: Builder(
            builder: (context) => MovableFlashButton(
              floor:
                  MediaQuery.paddingOf(context).bottom +
                  (_index == ShellTab.cart.index && cartCount > 0 ? 70 : 2),
            ),
          ),
        ),
      ],
    );
    final wide = context.width >= 900;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: VendoraMark(size: 40),
              ),
              destinations: [
                for (final d in items)
                  NavigationRailDestination(
                    icon: CountBadge(count: d.badge, child: Icon(d.icon)),
                    selectedIcon: CountBadge(
                      count: d.badge,
                      child: Icon(d.activeIcon),
                    ),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      // the floating bar is see-through: pages scroll on behind it
      extendBody: true,
      body: body,
      bottomNavigationBar: AppBottomBar(
        items: items,
        index: _index,
        onTap: (i) => setState(() => _index = i),
      ),
    );
  }
}
