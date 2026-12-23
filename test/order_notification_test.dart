import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/screens/account/open_notification.dart';
import 'package:vendora/screens/chat/conversations_screen.dart';
import 'package:vendora/screens/orders/order_detail_screen.dart';
import 'package:vendora/screens/orders/refund_detail_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';

import 'fake_api.dart';

Future<(FakeApi, AuthProvider)> _pump(WidgetTester tester, Widget home, {Map<String, dynamic>? shipment}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  late final FakeApi fake;
  await tester.runAsync(() async => fake = await FakeApi.create());
  if (shipment != null) (fake.account['order'] as Map)['shipment'] = shipment;
  final repo = fake.repo;
  final settings = SettingsProvider(prefs, repo);
  final catalog = CatalogProvider(repo);
  final auth = AuthProvider(repo, prefs);
  await tester.runAsync(() async {
    await auth.login('customer@example.com', 'secret123');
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

AppNotification _note(String event, String title, String url) =>
    AppNotification.fromJson({'id': '1', 'type': event, 'title': title, 'url': url});

const _orderUrl = 'http://127.0.0.1:8001/user/order-details?order_key=%23E0000001';

void main() {
  test('every order notification knows its order', () {
    for (final event in ['order.placed', 'order.shipped', 'payment.received', 'payment.refunded']) {
      expect(_note(event, 'x', _orderUrl).orderCode, '#E0000001', reason: event);
    }
    // no link: the title names it
    expect(_note('order.delivered', 'Order #E0000120 delivered', '').orderCode, '#E0000120');
    expect(_note('message.received', 'New reply about #1', '').orderCode, isNull);
  });

  test('a notification opens the page it is about', () {
    final order = notificationPage(_note('order.shipped', 'On the way', _orderUrl));
    expect((order as OrderDetailScreen).code, '#E0000001');
    expect(notificationPage(_note('refund.updated', 'Your refund is complete', 'http://x/user/refunds')), isA<RefundDetailScreen>());
    expect(notificationPage(_note('message.received', 'New reply', '')), isA<ConversationsScreen>());
    expect(notificationPage(_note('review.replied', 'The shop replied', '')), isNull);
  });

  testWidgets('an order opened by its number loads and shows the delivery details', (tester) async {
    await _pump(tester, const OrderDetailScreen.byCode('#E0000001'), shipment: {
      'number': 'SH0000082', 'status': 'Shipped', 'tracking_id': 'TRK-1', 'tracking_link': null,
      'estimated_at': '2026-12-20', 'delivered_at': null,
      'partner': {'name': 'Vendora delivery', 'phone': null},
      'delivery_person': {'name': 'Karim Hossain', 'phone': '01711111111'},
      'updates': [
        {'status': 'Shipped', 'description': 'x', 'date': '2026-12-16T10:00:00+06:00'},
        {'status': 'Pending', 'description': 'x', 'date': '2026-12-15T10:00:00+06:00'},
      ],
    });
    await _settle(tester);
    await _settle(tester);
    final list = find.byType(Scrollable).last;
    Future<void> see(String text) async {
      await tester.scrollUntilVisible(find.textContaining(text), 120, scrollable: list);
      expect(find.textContaining(text), findsWidgets);
    }

    await see('Delivery details');
    await see('Vendora delivery');
    await see('Karim Hossain · 01711111111');
    await see('SH0000082');
    await see('TRK-1');
    await see('Shipment updates');
    await see('Delivery address');
  });

  testWidgets('an order that cannot be opened says so', (tester) async {
    await _pump(tester, const OrderDetailScreen.byCode('#NOPE'));
    await _settle(tester);
    expect(find.text('Could not open #NOPE'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
