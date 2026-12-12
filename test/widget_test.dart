import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/state/cart_provider.dart';

import 'fake_api.dart';

void main() {
  late FakeApi api;
  late Catalog catalog;
  late CartProvider cart;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    api = await FakeApi.create();
    catalog = await api.repo.loadCatalog();
    cart = CartProvider(api.repo, await SharedPreferences.getInstance());
  });

  Product simple() => catalog.products.firstWhere((p) => !p.isVariable && p.inStock);

  test('catalog is built from the API', () {
    expect(catalog.config.name, isNotEmpty);
    expect(catalog.products, isNotEmpty);
    expect(catalog.categories, isNotEmpty);
    // every product points at a top-level category
    for (final p in catalog.products.where((p) => p.subCategoryId != 0)) {
      expect(catalog.categories.any((c) => c.id == p.categoryId), isTrue, reason: p.name);
    }
    expect(catalog.config.paymentMethods.map((m) => m.id), contains(PaymentMethod.cashOnDelivery));
  });

  test('variable products price and stock by the chosen variation', () {
    final p = catalog.products.firstWhere((p) => p.isVariable);
    final v = p.variations.last;
    expect(p.variationFor(v.values)?.id, v.id);
    expect(p.unitPrice(options: v.values), v.price);
    expect(p.stockFor(v.values), v.stock);
    expect(p.defaultOptions, isNotEmpty);
  });

  test('add merges the same line and respects stock', () {
    final p = simple();
    expect(cart.add(p, qty: 1), isTrue);
    expect(cart.add(p, qty: 1), isTrue);
    expect(cart.items.length, 1);
    expect(cart.count, 2);
    expect(cart.add(p, qty: 100000), isFalse);
  });

  test('cart lines sent to the API carry the variation', () {
    final p = catalog.products.firstWhere((p) => p.isVariable);
    cart.add(p);
    final line = cart.items.first.toLine();
    expect(line['product_id'], p.id);
    expect(line['variation_id'], p.defaultVariation!.id);
    expect(line['quantity'], 1);
  });

  test('server quote replaces the local estimate; coupons are validated by the server', () async {
    cart.add(simple(), qty: 2);
    expect(cart.totals(multiVendor: true).fromServer, isFalse);
    await cart.refreshQuote();
    final t = cart.totals(multiVendor: true);
    expect(t.fromServer, isTrue);
    expect(t.total, 270);
    await expectLater(cart.applyCoupon('NOPE'), throwsA(isA<ApiException>()));
    final c = await cart.applyCoupon('SAVE10');
    expect(c.value, 20);
    await cart.refreshQuote();
    expect(cart.totals(multiVendor: true).discount, 20);
  });

  test('login stores the token; wrong password shows the server message', () async {
    await expectLater(api.repo.login('customer@example.com', 'nope'), throwsA(predicate((e) => e is ApiException && e.message.contains('credentials'))));
    final user = await api.repo.login('customer@example.com', 'secret123');
    expect(user.email, 'customer@example.com');
    expect(api.repo.hasSession, isTrue);
    await api.repo.orders();
    expect(api.requests.last.headers['Authorization'], 'Bearer 1|test-token');
    await api.repo.logout();
    expect(api.repo.hasSession, isFalse);
  });

  test('placing an order: cash on delivery vs online payment', () async {
    await api.repo.login('customer@example.com', 'secret123');
    cart.add(simple());
    final address = (await api.repo.addresses()).first;
    final cod = await api.repo.placeOrder(OrderDraft(items: cart.selected, address: address, payment: PaymentMethod.all.first, couponCode: null, note: ''));
    expect(cod.paymentUrl, isNull);
    expect(cod.canCancel, isTrue);
    const online = PaymentMethod('bkash', 'bKash', '', Icons.wallet, Color(0xFFE2136E));
    final o = await api.repo.placeOrder(OrderDraft(items: cart.selected, address: address, payment: online, couponCode: null, note: ''));
    expect(o.paymentUrl, contains('app-pay'));
    expect(o.batch, isNotEmpty);
    final status = await api.repo.paymentStatus(o.batch);
    expect(status.state, PaymentState.paid);
  });

  test('orders, tickets and conversations parse', () async {
    await api.repo.login('customer@example.com', 'secret123');
    final orders = await api.repo.orders();
    expect(orders.first.items, isNotEmpty);
    expect(orders.first.status, OrderStatus.delivered);
    expect((await api.repo.tickets()).first.messages, isNotEmpty);
    expect((await api.repo.conversations()).first.vendorId, isNonZero);
    expect(await api.repo.trackOrder('#NOPE', 'x'), isNull);
  });
}
