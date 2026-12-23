import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/push.dart';
import 'data/api_client.dart';
import 'data/repository.dart';
import 'state/account_provider.dart';
import 'state/auth_provider.dart';
import 'state/cart_provider.dart';
import 'state/catalog_provider.dart';
import 'state/order_provider.dart';
import 'state/settings_provider.dart';
import 'state/wishlist_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await Push.init();

  // The Laravel API (see AppConfig.apiBaseUrl / --dart-define=API_BASE_URL).
  final ShopRepository repo = ApiShopRepository(ApiClient(prefs));

  runApp(
    MultiProvider(
      providers: [
        Provider<ShopRepository>.value(value: repo),
        ChangeNotifierProvider(create: (_) => SettingsProvider(prefs, repo)),
        ChangeNotifierProvider(create: (_) => AuthProvider(repo, prefs)),
        ChangeNotifierProvider(create: (_) => CatalogProvider(repo)),
        ChangeNotifierProvider(create: (_) => CartProvider(repo, prefs)),
        ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
        ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
        ChangeNotifierProvider(create: (_) => AccountProvider(repo, prefs)),
      ],
      child: const VendoraApp(),
    ),
  );
}
