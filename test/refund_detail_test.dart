import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/account/open_notification.dart';
import 'package:vendora/screens/orders/refund_detail_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/wishlist_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/order_provider.dart';
import 'package:vendora/state/settings_provider.dart';

import 'fake_api.dart';

Map<String, dynamic> _decided() => {
  'id': 12,
  'status': 'Complete',
  'reason': 'Wrong item received\nonno product diso',
  'amount': 5604.39,
  'admin_notes': 'Sorry for the mix-up',
  'photos_count': 1,
  'order_key': '#E0000129',
  'quantity': 1,
  'with_shipping': true,
  'shipping': 60,
  'payment_method': 'Cash',
  'restocked': true,
  'photos': ['http://shop.test/api/v1/refund-photos/12/0?signature=x'],
  'history': [
    {'status': 'Complete', 'date': '2026-12-19T01:30:00+06:00'},
    {'status': 'Requested', 'date': '2026-12-19T01:00:00+06:00'},
  ],
  'item': {
    'key': 'ITM-1',
    'name': 'Glossy White Wireless Earbuds Case',
    'thumbnail': '',
    'quantity': 1,
    'price': 5544.39,
    'total': 5604.39,
  },
  'created_at': '2026-12-19T01:00:00+06:00',
};

void main() {
  test('a refund notification opens that return', () {
    AppNotification note(String url) => AppNotification.fromJson({
      'type': 'refund.updated',
      'title': 'Your refund is complete',
      'url': url,
    });
    final page = notificationPage(note('https://shop.test/user/refund-request/ITM-1?refund=12'));
    expect(page, isA<RefundDetailScreen>());
    expect((page as RefundDetailScreen).id, '12');
    // older notifications carry no number: found by the product they name
    final old = notificationPage(note('https://shop.test/user/refunds'));
    expect((old as RefundDetailScreen).about, contains('Your refund is complete'));
  });

  test('return photos load from the app\'s own server address', () async {
    SharedPreferences.setMockInitialValues({});
    final fake = await FakeApi.create();
    // behind a proxy the server may write http:// or another host name
    fake.refundDetail = {
      ..._decided(),
      'photos': ['http://127.0.0.1:9000/api/v1/refund-photos/12/0?expires=1&signature=ab'],
    };
    final r = await fake.repo.refund('12');
    expect(r.photos, ['http://shop.test/api/v1/refund-photos/12/0?expires=1&signature=ab']);
  });

  test('a decided refund splits the product and the shipping', () {
    final r = RefundRequest.fromJson(_decided());
    expect(r.amountDecided, isTrue);
    expect(r.withShipping, isTrue);
    expect(r.itemAmount, closeTo(5544.39, .001));
    expect(r.reason, 'Wrong item received');
    expect(r.details, 'onno product diso');
    expect(r.history.map((h) => h.status), ['Complete', 'Requested']);
    expect(r.photos, hasLength(1));

    final pending = RefundRequest.fromJson({
      ...fixture('account')['refund'] as Map<String, dynamic>,
    });
    expect(pending.amountDecided, isFalse);
    expect(pending.withShipping, isFalse);
  });

  test(
    'the Returns tab also has delivered orders with a returned item',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final fake = await FakeApi.create();
      final order = fake.account['order'] as Map<String, dynamic>;
      final orders = OrderProvider(fake.repo);
      await orders.load();
      expect(orders.byStatus(OrderStatus.returned), isEmpty);

      (order['items'] as List).first['refund'] = {
        'id': 1,
        'status': 'Complete',
      };
      await orders.load(force: true);
      final returned = orders.byStatus(OrderStatus.returned);
      expect(returned, hasLength(1));
      expect(returned.first.status, OrderStatus.delivered);
      expect(returned.first.items.first.refundStatus, RefundStatus.complete);
      expect(returned.first.items.first.refundId, '1');
    },
  );

  for (final from in ['list', 'order', 'notification']) {
    testWidgets(
      'the details page shows the status, money, request and history (opened from the $from)',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        late final FakeApi fake;
        await tester.runAsync(() async => fake = await FakeApi.create());
        fake.refundDetail = _decided();
        fake.account['refund'] = _decided(); // the returns list
        final repo = fake.repo;
        final settings = SettingsProvider(prefs, repo);
        final catalog = CatalogProvider(repo);
        await tester.runAsync(() async {
          await catalog.load();
          settings.applyConfig(catalog.store);
        });
        final listCopy = RefundRequest.fromJson({
          ..._decided(),
          'photos': null,
          'history': null,
        });
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ShopRepository>.value(value: repo),
              ChangeNotifierProvider.value(value: settings),
              ChangeNotifierProvider.value(value: catalog),
              ChangeNotifierProvider(create: (_) => AuthProvider(repo, prefs)),
              ChangeNotifierProvider(create: (_) => OrderProvider(repo)),
              ChangeNotifierProvider(create: (_) => CartProvider(repo, prefs)),
              ChangeNotifierProvider(create: (_) => WishlistProvider(prefs)),
              ChangeNotifierProvider(
                create: (_) => AccountProvider(repo, prefs),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: switch (from) {
                'order' => const RefundDetailScreen.byId('12'),
                // an older notification: no number, only the product's name
                'notification' => const RefundDetailScreen.about(
                  'Your refund is complete\nThe refund for Glossy White Wireless Earbuds Case (TK 5,604.39) has been paid.',
                ),
                _ => RefundDetailScreen(refund: listCopy),
              },
            ),
          ),
        );
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Return #12'), findsOneWidget);
        expect(find.text('Return complete'), findsOneWidget);
        expect(find.text('Sorry for the mix-up'), findsOneWidget);
        expect(find.text('Total refund'), findsOneWidget);
        expect(find.text('Shipping charge'), findsOneWidget);
        expect(find.text('Wrong item received'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('Requested'), findsOneWidget);
        expect(
          fake.requests.any((r) => r.url.path.endsWith('/refunds/12')),
          isTrue,
        );
      },
    );
  }
}
