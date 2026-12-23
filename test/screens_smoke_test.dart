import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/account/account_screen.dart';
import 'package:vendora/screens/account/addresses_screen.dart';
import 'package:vendora/screens/account/edit_profile_screen.dart';
import 'package:vendora/screens/account/notifications_screen.dart';
import 'package:vendora/screens/account/settings_screen.dart';
import 'package:vendora/screens/auth/forgot_password_screen.dart';
import 'package:vendora/screens/auth/login_screen.dart';
import 'package:vendora/screens/auth/register_screen.dart';
import 'package:vendora/screens/blog/blog_screen.dart';
import 'package:vendora/screens/brand/brands_screen.dart';
import 'package:vendora/screens/chat/chat_screen.dart';
import 'package:vendora/screens/chat/conversations_screen.dart';
import 'package:vendora/screens/checkout/order_success_screen.dart';
import 'package:vendora/screens/checkout/payment_screen.dart';
import 'package:vendora/screens/main_shell.dart';
import 'package:vendora/screens/onboarding_screen.dart';
import 'package:vendora/screens/orders/invoice_screen.dart';
import 'package:vendora/screens/orders/refund_request_screen.dart';
import 'package:vendora/screens/orders/refunds_screen.dart';
import 'package:vendora/screens/orders/track_order_screen.dart';
import 'package:vendora/screens/orders/write_review_screen.dart';
import 'package:vendora/screens/pages/static_page_screen.dart';
import 'package:vendora/screens/product/reviews_screen.dart';
import 'package:vendora/screens/search/search_screen.dart';
import 'package:vendora/screens/support/ticket_create_screen.dart';
import 'package:vendora/screens/support/ticket_detail_screen.dart';
import 'package:vendora/screens/support/tickets_screen.dart';
import 'package:vendora/screens/wishlist/wishlist_screen.dart';
import 'package:vendora/screens/cart/cart_screen.dart';
import 'package:vendora/screens/category/categories_screen.dart';
import 'package:vendora/screens/checkout/checkout_screen.dart';
import 'package:vendora/screens/checkout/choose_payment_screen.dart';
import 'package:vendora/screens/compare/compare_screen.dart';
import 'package:vendora/screens/coupons/coupons_screen.dart';
import 'package:vendora/screens/flash/flash_sale_screen.dart';
import 'package:vendora/screens/home/home_screen.dart';
import 'package:vendora/screens/orders/order_detail_screen.dart';
import 'package:vendora/screens/orders/orders_screen.dart';
import 'package:vendora/screens/product/product_detail_screen.dart';
import 'package:vendora/screens/shop/product_list_screen.dart';
import 'package:vendora/screens/store/store_detail_screen.dart';
import 'package:vendora/screens/store/stores_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'package:vendora/widgets/home_skeleton.dart';
import 'package:vendora/widgets/common.dart';

import 'fake_api.dart';

void main() {
  for (final (dark, w) in [(false, 390.0), (true, 390.0), (false, 360.0), (true, 1280.0)]) {
    testWidgets('screens render without errors (dark: $dark, width: $w)', (tester) async {
      tester.view.physicalSize = Size(w * 3, 844 * 3);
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
      final orders = OrderProvider(repo);
      final account = AccountProvider(repo, prefs);
      await tester.runAsync(() async {
        await catalog.load();
        expect(catalog.error, isNull);
        settings.applyConfig(catalog.store);
        await auth.login('customer@example.com', 'secret123');
        await orders.load();
        await account.load();
      });
      final c = catalog.c;
      cart.add(c.products[3]);
      cart.add(c.products[10], qty: 2);

      Future<void> show(Widget w) async {
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<ShopRepository>.value(value: repo),
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
            ChangeNotifierProvider.value(value: orders),
            ChangeNotifierProvider.value(value: account),
          ],
          child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: w),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        final err = tester.takeException();
        if (err is FlutterError) debugPrint(err.toStringDeep());
        expect(err, isNull, reason: '${w.runtimeType}');
      }

      final p = c.products.firstWhere((p) => p.options.isNotEmpty, orElse: () => c.products.first);
      final o = orders.orders.first;
      await show(const HomeScreen());
      await show(const CategoriesScreen());
      await show(const StoresScreen());
      await show(StoreDetailScreen(vendor: c.vendors.first));
      await show(ProductDetailScreen(product: p));
      await show(ProductDetailScreen(product: c.products.firstWhere((x) => x.flash != null, orElse: () => c.products.last)));
      await show(ProductListScreen(query: ProductQuery(title: 'Electronics', categoryId: c.categories.first.id)));
      await show(FlashSaleScreen(sale: c.flashSales.first));
      await show(const FlashSalesScreen());
      await show(const CouponsScreen());
      await show(const CartScreen());
      await show(const CheckoutScreen());
      await show(ChoosePaymentScreen(address: account.addresses.first));
      await show(const OrdersScreen());
      await show(OrderDetailScreen(order: o));
      // two items delivered, one cancelled out of the order
      final partial = Order.fromJson({
        'key': '#E1, #E2', // not one order on the server: shown as given
        'status': 'Delivered',
        'payment_status': 'Paid',
        'payment_method': 'cash on delivery',
        'date': '2026-12-16T12:00:00Z',
        'totals': {'items': 300, 'tax': 30, 'total': 220, 'cancelled': 110},
        'items': [
          {'key': 'A', 'name': 'Hammer', 'quantity': 1, 'price': 200, 'total': 220, 'status': 'Delivered', 'can_review': true, 'can_refund': true},
          {'key': 'B', 'name': 'Cordless drill', 'quantity': 1, 'price': 100, 'total': 110, 'status': 'Cancelled', 'cancel_reason': 'stock out'},
        ],
      });
      await show(OrderDetailScreen(key: UniqueKey(), order: partial));
      await tester.scrollUntilVisible(find.text('stock out'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget, reason: 'only the delivered item');
      await tester.scrollUntilVisible(find.text('Cancelled items'), 200, scrollable: find.byType(Scrollable).first);
      await show(InvoiceScreen(key: UniqueKey(), order: partial));
      expect(find.textContaining('Cancelled items'), findsOneWidget);
      await show(const AccountScreen());
      await show(const CompareScreen());
      await show(const MainShell());
      await show(const OnboardingScreen());
      await show(const LoginScreen());
      await show(const RegisterScreen());
      await show(const ForgotPasswordScreen());
      await show(const SearchScreen());
      await show(const BrandsScreen());
      await show(ReviewsScreen(product: p));
      await show(const WishlistScreen());
      await show(const NotificationsScreen());
      await show(const SettingsScreen());
      await show(const EditProfileScreen());
      await show(const AddressesScreen());
      await show(const TicketsScreen());
      await show(const TicketCreateScreen());
      await show(TicketDetailScreen(ticket: account.tickets.first));
      await show(const ConversationsScreen());
      await show(ChatScreen(vendor: c.vendors.first, product: p));
      await show(const BlogScreen());
      await show(BlogDetailScreen(post: c.blogs.first));
      await show(const StaticPageScreen(page: StaticPage.faq));
      await show(const TrackOrderScreen());
      await show(InvoiceScreen(order: o));
      await show(RefundRequestScreen(order: o));
      await show(const RefundsScreen());
      await show(WriteReviewScreen(order: o, item: o.items.first));
      await show(PaymentScreen(order: o));
      await show(OrderSuccessScreen(order: o));
      // loading skeletons
      await show(const Scaffold(body: SkeletonList()));
      await show(const Scaffold(body: SkeletonList(avatar: true, card: false)));
      await show(const Scaffold(body: SkeletonGrid()));
      await show(const Scaffold(body: CustomScrollView(slivers: [SkeletonGrid(count: 2, sliver: true)])));
      await show(const Scaffold(body: SkeletonDetail()));
      await show(const Scaffold(body: SkeletonChat()));
      await show(const Scaffold(body: HomeSkeleton()));
      await show(const Scaffold(body: SingleChildScrollView(child: SkeletonParagraph())));
      await tester.pumpWidget(const SizedBox()); // dispose timers
    });
  }
}
