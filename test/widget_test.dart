import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/state/cart_provider.dart';

void main() {
  late MockShopRepository repo;
  late CartProvider cart;
  late Product cheap;
  late Product pricey;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = MockShopRepository();
    final catalog = await repo.loadCatalog();
    cart = CartProvider(repo, await SharedPreferences.getInstance());
    final byPrice = catalog.products.where((p) => p.stock > 20 && p.flash == null && p.wholesale.isEmpty && p.options.isEmpty).toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    cheap = byPrice.firstWhere((p) => p.vendorId == 4 && !p.freeShipping && p.salePrice < 20);
    pricey = byPrice.lastWhere((p) => p.vendorId == 1);
  });

  test('catalog builds categories, vendors and products', () async {
    final c = await repo.loadCatalog();
    expect(c.products.length, greaterThan(150));
    expect(c.vendors.length, 7);
    expect(c.categories.every((cat) => cat.children.isNotEmpty), isTrue);
  });

  test('add merges same product and respects stock', () {
    expect(cart.add(cheap, qty: 2), isTrue);
    expect(cart.add(cheap, qty: 1), isTrue);
    expect(cart.items.length, 1);
    expect(cart.count, 3);
    expect(cart.add(cheap, qty: cheap.stock), isFalse);
  });

  test('shipping is charged per store in multi-vendor mode only', () {
    cart.add(cheap);
    cart.add(pricey);
    final multi = cart.totals(multiVendor: true);
    final single = cart.totals(multiVendor: false);
    expect(multi.shipments, 2);
    expect(single.shipments, 1);
    // pricey store ships free (>= threshold), the cheap one pays standard
    expect(multi.shipping, closeTo(ShippingMethod.all.first.fee, 0.001));
    expect(single.shipping, 0); // whole order over the free threshold
  });

  test('coupons validate min spend, vendor scope and expiry', () async {
    cart.add(cheap);
    await expectLater(cart.applyCoupon('TECH15'), throwsA(isA<ApiException>()));
    await expectLater(cart.applyCoupon('SUMMER25'), throwsA(isA<ApiException>()));
    await expectLater(cart.applyCoupon('NOPE'), throwsA(isA<ApiException>()));
    cart.add(pricey);
    final c = await cart.applyCoupon('tech15');
    expect(c.code, 'TECH15');
    final t = cart.totals(multiVendor: true);
    expect(t.discount, lessThanOrEqualTo(60));
    expect(t.discount, greaterThan(0));
  });

  test('placing and cancelling an order', () async {
    cart.add(cheap, qty: 2);
    final addr = (await repo.addresses()).first;
    final t = cart.totals(multiVendor: true);
    final order = await repo.placeOrder(OrderDraft(
      items: cart.selected, address: addr, payment: PaymentMethod.all.first, shippingMethod: ShippingMethod.all.first,
      subtotal: t.subtotal, shipping: t.shipping, discount: t.discount, tax: t.tax, couponCode: null, note: '',
    ));
    expect(order.status, OrderStatus.pending);
    expect(order.total, closeTo(t.total, 0.001));
    await repo.cancelOrder(order.code, 'test');
    expect(order.status, OrderStatus.cancelled);
    expect(() => repo.cancelOrder(order.code, 'again'), throwsA(isA<ApiException>()));
  });
}
