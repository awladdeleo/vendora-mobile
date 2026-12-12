import 'dart:math';

import 'mock_catalog.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class OrderDraft {
  final List<CartItem> items;
  final Address address;
  final PaymentMethod payment;
  final ShippingMethod shippingMethod;
  final double subtotal;
  final double shipping;
  final double discount;
  final double tax;
  final String? couponCode;
  final String note;
  const OrderDraft({
    required this.items,
    required this.address,
    required this.payment,
    required this.shippingMethod,
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.tax,
    required this.couponCode,
    required this.note,
  });
}

/// Contract between the app and the backend.
///
/// Implement this with HTTP calls to the Laravel API (see `AppConfig.apiBaseUrl`)
/// and swap the implementation in `main.dart`. Screens and providers only
/// depend on this interface.
abstract class ShopRepository {
  Future<Catalog> loadCatalog();

  // Auth
  Future<User> login(String email, String password);
  Future<User> register({required String name, required String email, required String phone, required String password});
  Future<User> socialLogin(String provider);
  Future<void> sendPasswordResetCode(String email);
  Future<void> verifyResetCode(String email, String code);
  Future<void> resetPassword(String email, String code, String password);
  Future<User> updateProfile(User user);
  Future<void> changePassword(String current, String next);

  // Checkout & orders
  Future<Coupon> validateCoupon(String code, {required double subtotal, required Map<int, double> vendorSubtotals});
  Future<Order> placeOrder(OrderDraft draft);
  Future<void> confirmPayment(String orderCode);
  Future<List<Order>> orders();
  Future<Order?> trackOrder(String code, String contact);
  Future<void> cancelOrder(String code, String reason);
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, required int photoCount});
  Future<List<RefundRequest>> refunds();
  Future<Review> submitReview({required Order order, required OrderItem item, required double rating, required String comment, required int photoCount, required String userName});

  // Account
  Future<List<Address>> addresses();
  Future<Address> saveAddress(Address address);
  Future<void> deleteAddress(String id);
  Future<void> setDefaultAddress(String id);
  Future<List<AppNotification>> notifications();
  Future<List<SupportTicket>> tickets();
  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message, required String author});
  Future<void> replyTicket(SupportTicket t, String text, String author);
  Future<void> setTicketStatus(SupportTicket t, TicketStatus status);
  Future<TicketMessage?> awaitStaffReply(SupportTicket t);
  Future<List<Conversation>> conversations();
  Future<Conversation> sendMessage(int vendorId, String text, {int? productId});
  Future<ChatMessage?> awaitVendorReply(Conversation c);
  Future<void> subscribeNewsletter(String email);
}

/// In-memory backend used while the Laravel JSON API is being built.
class MockShopRepository implements ShopRepository {
  final _rand = Random();
  late final Catalog _catalog = buildDemoCatalog();
  final List<Order> _orders = [];
  final List<RefundRequest> _refunds = [];
  final List<Address> _addresses = [];
  final List<AppNotification> _notifications = [];
  final List<SupportTicket> _tickets = [];
  final List<Conversation> _conversations = [];
  bool _seeded = false;
  String _password = '123456';

  Future<void> _latency([int ms = 450]) => Future.delayed(Duration(milliseconds: ms ~/ 2 + _rand.nextInt(ms ~/ 2)));

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final now = DateTime.now();
    final home = Address(
      id: 'a1', label: 'Home', name: 'Demo Customer', phone: '+880 1712 345678',
      line1: 'House 12, Road 5, Block C', area: 'Banani', city: 'Dhaka', zip: '1213', country: 'Bangladesh', isDefault: true,
    );
    final office = Address(
      id: 'a2', label: 'Office', name: 'Demo Customer', phone: '+880 1812 000111',
      line1: 'Level 9, Tower 2, Gulshan Avenue', area: 'Gulshan 1', city: 'Dhaka', zip: '1212', country: 'Bangladesh',
    );
    _addresses.addAll([home, office]);

    final p = _catalog.products;
    OrderItem item(Product pr, int qty) => OrderItem(
          productId: pr.id, name: pr.name, image: pr.thumbnail, price: pr.salePrice, qty: qty,
          options: pr.defaultOptions, vendorId: pr.vendorId,
        );
    Order mk(String code, int daysAgo, OrderStatus status, List<OrderItem> items, PaymentMethod pm, {bool paid = true}) {
      final sub = items.fold<double>(0, (s, i) => s + i.total);
      final flowIdx = OrderStatus.flow.indexOf(status);
      final hist = <OrderHistory>[];
      final start = now.subtract(Duration(days: daysAgo));
      if (status.isTerminal) {
        hist.add(OrderHistory(OrderStatus.pending, start, 'Order placed'));
        hist.add(OrderHistory(status, start.add(const Duration(hours: 5)), status == OrderStatus.cancelled ? 'Cancelled by customer: changed my mind' : 'Item returned to seller'));
      } else {
        const notes = ['Order placed', 'Seller confirmed your order', 'Packed and ready for pickup', 'Handed over to courier', 'Delivered to customer'];
        for (var i = 0; i <= flowIdx; i++) {
          hist.add(OrderHistory(OrderStatus.flow[i], start.add(Duration(hours: i * 18)), notes[i]));
        }
      }
      return Order(
        code: code, date: start, status: status, items: items, address: home, payment: pm, paid: paid,
        shippingMethod: ShippingMethod.all.first, subtotal: sub, shipping: sub > 50 ? 0 : 4.99, discount: 0,
        tax: double.parse((sub * 0.05).toStringAsFixed(2)), history: hist,
        trackingNumber: flowIdx >= 3 ? 'VND${code.substring(code.length - 6)}BD' : null,
      );
    }

    _orders.addAll([
      mk('ORD-20261208-4471', 4, OrderStatus.shipped, [item(p[100], 1), item(p[3], 2)], PaymentMethod.all[1]),
      mk('ORD-20261210-5120', 2, OrderStatus.pending, [item(p[60], 1)], PaymentMethod.all[0], paid: false),
      mk('ORD-20261121-3318', 21, OrderStatus.delivered, [item(p[120], 1), item(p[45], 1), item(p[150], 3)], PaymentMethod.all[2]),
      mk('ORD-20261102-2097', 40, OrderStatus.delivered, [item(p[10], 1)], PaymentMethod.all[1]),
      mk('ORD-20261015-1984', 58, OrderStatus.cancelled, [item(p[80], 1)], PaymentMethod.all[0], paid: false),
    ]);
    _orders[3].items.first.reviewed = true;

    _refunds.add(RefundRequest(
      id: 'RF-1042', orderCode: _orders[3].code, items: [_orders[3].items.first], reason: 'Item damaged',
      details: 'The box was crushed and the item has a scratch on the side.', amount: _orders[3].items.first.total,
      date: now.subtract(const Duration(days: 35)), status: RefundStatus.complete, photoCount: 2,
    ));
    _orders[3].items.first.refundRequested = true;

    _notifications.addAll([
      AppNotification(id: 1, title: 'Your order has shipped 🚚', body: 'Order ${_orders[0].code} is on its way. Track it in My Orders.', date: now.subtract(const Duration(hours: 3)), type: NotificationType.order),
      AppNotification(id: 2, title: 'Mega Flash Sale is live ⚡', body: 'Up to 60% off for the next few hours only. Don\'t miss out!', date: now.subtract(const Duration(hours: 5)), type: NotificationType.promo),
      AppNotification(id: 3, title: 'New message from TechNest', body: 'Yes, this model supports fast charging up to 45W.', date: now.subtract(const Duration(days: 1)), type: NotificationType.message),
      AppNotification(id: 4, title: 'Refund completed', body: 'Your refund RF-1042 has been credited to your original payment method.', date: now.subtract(const Duration(days: 30)), type: NotificationType.order, read: true),
      AppNotification(id: 5, title: 'Welcome to Vendora 🎉', body: 'Use code WELCOME10 to get 10% off your first order.', date: now.subtract(const Duration(days: 60)), type: NotificationType.system, read: true),
    ]);

    _tickets.add(SupportTicket(
      id: 'TKT-3021', subject: 'Payment deducted twice', category: 'Payment', priority: 'High', orderCode: _orders[3].code,
      createdAt: now.subtract(const Duration(days: 38)), status: TicketStatus.closed,
      messages: [
        TicketMessage(fromStaff: false, author: 'You', text: 'I was charged twice for my order. Please check.', date: now.subtract(const Duration(days: 38))),
        TicketMessage(fromStaff: true, author: 'Sarah · Support', text: 'Sorry about that! The duplicate charge was an authorisation hold and has been released. It may take 3-5 days to appear.', date: now.subtract(const Duration(days: 37))),
      ],
    ));

    _conversations.add(Conversation(
      id: 'c1', vendorId: 1, unread: 1,
      messages: [
        ChatMessage(fromMe: false, text: 'Hi! Welcome to TechNest. How can we help you today?', date: now.subtract(const Duration(days: 1, hours: 2))),
        ChatMessage(fromMe: true, text: 'Does this phone support fast charging?', date: now.subtract(const Duration(days: 1, hours: 1))),
        ChatMessage(fromMe: false, text: 'Yes, this model supports fast charging up to 45W.', date: now.subtract(const Duration(days: 1))),
      ],
    ));
  }

  // ─── Catalog ────────────────────────────────────────────────────────────
  @override
  Future<Catalog> loadCatalog() async {
    await _latency(700);
    _seed();
    return _catalog;
  }

  // ─── Auth ───────────────────────────────────────────────────────────────
  @override
  Future<User> login(String email, String password) async {
    await _latency(900);
    if (!email.contains('@')) throw ApiException('Please enter a valid email address.');
    if (password != _password) throw ApiException('Incorrect email or password. Try the demo password ($_password).');
    final local = email.split('@').first;
    final name = email.toLowerCase() == 'demo@vendora.com'
        ? 'Demo Customer'
        : local.split(RegExp(r'[._-]')).where((s) => s.isNotEmpty).map((s) => s[0].toUpperCase() + s.substring(1)).join(' ');
    return User(id: 1, name: name, email: email, phone: '+880 1712 345678');
  }

  @override
  Future<User> register({required String name, required String email, required String phone, required String password}) async {
    await _latency(1000);
    if (email.toLowerCase() == 'taken@vendora.com') throw ApiException('This email is already registered.');
    _password = password;
    return User(id: 2, name: name, email: email, phone: phone);
  }

  @override
  Future<User> socialLogin(String provider) async {
    await _latency(1100);
    return User(id: 3, name: 'Demo Customer', email: 'demo.$provider@vendora.com', phone: '');
  }

  @override
  Future<void> sendPasswordResetCode(String email) async {
    await _latency(800);
    if (!email.contains('@')) throw ApiException('Please enter a valid email address.');
  }

  @override
  Future<void> verifyResetCode(String email, String code) async {
    await _latency(700);
    if (code != '1234') throw ApiException('Invalid code. Use 1234 in the demo.');
  }

  @override
  Future<void> resetPassword(String email, String code, String password) async {
    await _latency(800);
    _password = password;
  }

  @override
  Future<User> updateProfile(User user) async {
    await _latency(700);
    return user;
  }

  @override
  Future<void> changePassword(String current, String next) async {
    await _latency(800);
    if (current != _password) throw ApiException('Current password is incorrect.');
    _password = next;
  }

  // ─── Checkout & orders ──────────────────────────────────────────────────
  @override
  Future<Coupon> validateCoupon(String code, {required double subtotal, required Map<int, double> vendorSubtotals}) async {
    await _latency(600);
    final c = _catalog.coupons.where((c) => c.code.toUpperCase() == code.trim().toUpperCase()).firstOrNull;
    if (c == null) throw ApiException('Coupon "$code" does not exist.');
    if (c.expiresAt.isBefore(DateTime.now())) throw ApiException('This coupon has expired.');
    final base = c.vendorId == null ? subtotal : (vendorSubtotals[c.vendorId] ?? 0);
    if (c.vendorId != null && base == 0) {
      throw ApiException('This coupon is only valid for ${_catalog.vendor(c.vendorId!)?.name ?? 'another store'} products.');
    }
    if (base < c.minSpend) throw ApiException('Spend at least \$${c.minSpend.toStringAsFixed(0)} to use this coupon.');
    return c;
  }

  @override
  Future<Order> placeOrder(OrderDraft d) async {
    await _latency(1200);
    _seed();
    final now = DateTime.now();
    final code = 'ORD-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${1000 + _rand.nextInt(8999)}';
    final order = Order(
      code: code,
      date: now,
      status: OrderStatus.pending,
      items: d.items
          .map((c) => OrderItem(
                productId: c.product.id, name: c.product.name, image: c.product.thumbnail, price: c.unitPrice,
                qty: c.qty, options: Map.of(c.options), vendorId: c.product.vendorId,
              ))
          .toList(),
      address: d.address,
      payment: d.payment,
      paid: false,
      shippingMethod: d.shippingMethod,
      subtotal: d.subtotal,
      shipping: d.shipping,
      discount: d.discount,
      tax: d.tax,
      couponCode: d.couponCode,
      note: d.note,
      history: [OrderHistory(OrderStatus.pending, now, 'Order placed')],
    );
    _orders.insert(0, order);
    _notifications.insert(
      0,
      AppNotification(id: now.millisecondsSinceEpoch, title: 'Order placed successfully', body: 'We received your order $code. We\'ll notify you when it ships.', date: now, type: NotificationType.order),
    );
    return order;
  }

  @override
  Future<void> confirmPayment(String orderCode) async {
    await _latency(1500);
    final o = _orders.firstWhere((o) => o.code == orderCode);
    o.paid = true;
    o.status = OrderStatus.confirmed;
    o.history.add(OrderHistory(OrderStatus.confirmed, DateTime.now(), 'Payment received via ${o.payment.name}'));
  }

  @override
  Future<List<Order>> orders() async {
    await _latency();
    _seed();
    return List.of(_orders);
  }

  @override
  Future<Order?> trackOrder(String code, String contact) async {
    await _latency(800);
    _seed();
    return _orders.where((o) => o.code.toUpperCase() == code.trim().toUpperCase()).firstOrNull;
  }

  @override
  Future<void> cancelOrder(String code, String reason) async {
    await _latency(800);
    final o = _orders.firstWhere((o) => o.code == code);
    if (!o.canCancel) throw ApiException('This order can no longer be cancelled.');
    o.status = OrderStatus.cancelled;
    o.history.add(OrderHistory(OrderStatus.cancelled, DateTime.now(), 'Cancelled by customer: $reason'));
  }

  @override
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, required int photoCount}) async {
    await _latency(1000);
    for (final i in items) {
      i.refundRequested = true;
    }
    final r = RefundRequest(
      id: 'RF-${1100 + _refunds.length}', orderCode: order.code, items: items, reason: reason, details: details,
      amount: items.fold(0, (s, i) => s + i.total), date: DateTime.now(), status: RefundStatus.pending, photoCount: photoCount,
    );
    _refunds.insert(0, r);
    return r;
  }

  @override
  Future<List<RefundRequest>> refunds() async {
    await _latency();
    _seed();
    return List.of(_refunds);
  }

  @override
  Future<Review> submitReview({required Order order, required OrderItem item, required double rating, required String comment, required int photoCount, required String userName}) async {
    await _latency(900);
    item.reviewed = true;
    final r = Review(id: DateTime.now().millisecondsSinceEpoch, userName: userName, rating: rating, comment: comment, date: DateTime.now());
    final p = _catalog.product(item.productId);
    if (p != null) {
      p.reviews.insert(0, r);
      p.rating = double.parse(((p.rating * (p.reviews.length - 1) + rating) / p.reviews.length).toStringAsFixed(2));
    }
    return r;
  }

  // ─── Account ────────────────────────────────────────────────────────────
  @override
  Future<List<Address>> addresses() async {
    await _latency(300);
    _seed();
    return List.of(_addresses);
  }

  @override
  Future<Address> saveAddress(Address a) async {
    await _latency(600);
    final id = a.id.isEmpty ? 'a${DateTime.now().millisecondsSinceEpoch}' : a.id;
    final saved = Address(
      id: id, label: a.label, name: a.name, phone: a.phone, line1: a.line1, area: a.area, city: a.city,
      zip: a.zip, country: a.country, isDefault: a.isDefault || _addresses.isEmpty,
    );
    final i = _addresses.indexWhere((x) => x.id == id);
    if (saved.isDefault) {
      for (var k = 0; k < _addresses.length; k++) {
        _addresses[k] = _addresses[k].copyWith(isDefault: false);
      }
    }
    if (i >= 0) {
      _addresses[i] = saved;
    } else {
      _addresses.add(saved);
    }
    return saved;
  }

  @override
  Future<void> deleteAddress(String id) async {
    await _latency(400);
    final wasDefault = _addresses.firstWhere((a) => a.id == id).isDefault;
    _addresses.removeWhere((a) => a.id == id);
    if (wasDefault && _addresses.isNotEmpty) _addresses[0] = _addresses[0].copyWith(isDefault: true);
  }

  @override
  Future<void> setDefaultAddress(String id) async {
    await _latency(300);
    for (var k = 0; k < _addresses.length; k++) {
      _addresses[k] = _addresses[k].copyWith(isDefault: _addresses[k].id == id);
    }
  }

  @override
  Future<List<AppNotification>> notifications() async {
    await _latency(300);
    _seed();
    return _notifications;
  }

  @override
  Future<List<SupportTicket>> tickets() async {
    await _latency(300);
    _seed();
    return _tickets;
  }

  @override
  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message, required String author}) async {
    await _latency(900);
    final t = SupportTicket(
      id: 'TKT-${3100 + _tickets.length}', subject: subject, category: category, priority: priority, orderCode: orderCode,
      createdAt: DateTime.now(), status: TicketStatus.open,
      messages: [TicketMessage(fromStaff: false, author: author, text: message, date: DateTime.now())],
    );
    _tickets.insert(0, t);
    return t;
  }

  @override
  Future<void> replyTicket(SupportTicket t, String text, String author) async {
    await _latency(400);
    t.messages.add(TicketMessage(fromStaff: false, author: author, text: text, date: DateTime.now()));
    t.status = TicketStatus.open;
  }

  @override
  Future<void> setTicketStatus(SupportTicket t, TicketStatus status) async {
    await _latency(500);
    t.status = status;
  }

  @override
  Future<TicketMessage?> awaitStaffReply(SupportTicket t) async {
    await Future.delayed(const Duration(seconds: 3));
    if (t.status == TicketStatus.closed) return null;
    final m = TicketMessage(
      fromStaff: true,
      author: 'Sarah · Support',
      text: 'Thanks for reaching out! We\'ve received your message and a specialist is looking into it. We\'ll update this ticket shortly.',
      date: DateTime.now(),
    );
    t.messages.add(m);
    t.status = TicketStatus.answered;
    return m;
  }

  @override
  Future<List<Conversation>> conversations() async {
    await _latency(300);
    _seed();
    return _conversations;
  }

  @override
  Future<Conversation> sendMessage(int vendorId, String text, {int? productId}) async {
    await _latency(250);
    var c = _conversations.where((c) => c.vendorId == vendorId).firstOrNull;
    if (c == null) {
      c = Conversation(id: 'c${DateTime.now().millisecondsSinceEpoch}', vendorId: vendorId, messages: []);
      _conversations.insert(0, c);
    } else {
      _conversations
        ..remove(c)
        ..insert(0, c);
    }
    c.messages.add(ChatMessage(fromMe: true, text: text, date: DateTime.now(), productId: productId));
    return c;
  }

  @override
  Future<ChatMessage?> awaitVendorReply(Conversation c) async {
    await Future.delayed(const Duration(milliseconds: 2200));
    const replies = [
      'Thanks for your message! Let me check that for you.',
      'Yes, it\'s in stock and ships within 24 hours.',
      'Great question — this comes with an official warranty.',
      'We can offer free shipping if you order 2 or more items.',
    ];
    final m = ChatMessage(fromMe: false, text: replies[_rand.nextInt(replies.length)], date: DateTime.now());
    c.messages.add(m);
    return m;
  }

  @override
  Future<void> subscribeNewsletter(String email) async {
    await _latency(600);
    if (!email.contains('@')) throw ApiException('Please enter a valid email address.');
  }
}
