import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'api_client.dart';
import 'catalog.dart';
import 'json.dart';
import 'models.dart';

export 'api_client.dart' show ApiException;
export 'catalog.dart';

class OrderDraft {
  final List<CartItem> items;
  final Address address;
  final PaymentMethod payment;
  final String? couponCode;
  final String note;
  const OrderDraft({
    required this.items,
    required this.address,
    required this.payment,
    required this.couponCode,
    required this.note,
  });
}

/// Where an online payment stands (`GET /checkout/{batch}`).
enum PaymentState { paid, awaitingPayment, cashOnDelivery, failed }

class PaymentStatus {
  final PaymentState state;
  final String? paymentUrl;
  final List<Order> orders;
  const PaymentStatus(this.state, this.paymentUrl, this.orders);
}

/// Contract between the app and the backend. Screens and providers only
/// depend on this interface; [ApiShopRepository] implements it over HTTP.
abstract class ShopRepository {
  Future<Catalog> loadCatalog();
  Future<String> blogContent(BlogPost post);
  Future<Product?> productDetail(int id, {required int Function(int) topCategoryOf});

  // Auth
  bool get hasSession;
  set onSessionExpired(void Function()? callback);
  Future<User> login(String email, String password);
  Future<User> register({required String name, required String email, required String phone, required String password});
  Future<User> socialLogin(String provider);
  Future<User> me();
  Future<void> logout();
  Future<void> sendPasswordResetCode(String email);
  Future<void> verifyResetCode(String email, String code);
  Future<void> resetPassword(String email, String code, String password);
  Future<User> updateProfile(User user);
  Future<void> changePassword(String current, String next);

  // Locale / currency sent with every call
  void setLocale(String languageCode);
  void setCurrency(String code);

  // Cart, checkout & orders
  Future<CartQuote> quote(List<CartItem> items, {String? couponCode});
  Future<Coupon> validateCoupon(String code, List<CartItem> items);
  Future<Order> placeOrder(OrderDraft draft);
  Future<PaymentStatus> paymentStatus(String batch);
  Future<List<Order>> orders();
  Future<Order> order(String code);
  Future<Order?> trackOrder(String code, String contact);
  Future<Order> cancelOrder(String code, String reason);
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, required int photoCount});
  Future<List<RefundRequest>> refunds();
  Future<void> submitReview({required Order order, required OrderItem item, required double rating, required String comment, required int photoCount, required String userName});

  // Account
  Future<List<Address>> addresses();
  Future<Address> saveAddress(Address address);
  Future<void> deleteAddress(String id);
  Future<void> setDefaultAddress(String id);
  Future<List<AppNotification>> notifications();
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();
  Future<void> deleteNotification(String id);
  Future<List<SupportTicket>> tickets();
  Future<SupportTicket> ticket(String key);
  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message});
  Future<SupportTicket> replyTicket(SupportTicket t, String text);
  Future<SupportTicket> setTicketStatus(SupportTicket t, TicketStatus status);
  Future<List<Conversation>> conversations();
  Future<Conversation> conversation(String key);
  Future<Conversation> sendMessage(int vendorId, String text, {String? conversationKey});
  Future<void> subscribeNewsletter(String email);
}

/// The Laravel JSON API (`/api/v1`).
class ApiShopRepository implements ShopRepository {
  final ApiClient api;
  ApiShopRepository(this.api);

  int _refundDays = 0;

  @override
  bool get hasSession => api.hasToken;

  @override
  set onSessionExpired(void Function()? callback) => api.onUnauthenticated = callback;

  @override
  void setLocale(String languageCode) => api.locale = languageCode;

  @override
  void setCurrency(String code) => api.currency = code;

  static Map<String, dynamic> _map(Map<String, dynamic> res) => asMap(res['data']);
  static List<dynamic> _list(Map<String, dynamic> res) => asList(res['data']);

  // ─── Catalog ────────────────────────────────────────────────────────────

  static const _bannerGradients = [
    LinearGradient(colors: [Color(0xFF6A4BFF), Color(0xFF9B3BF5)]),
    LinearGradient(colors: [Color(0xFFFF6B9A), Color(0xFFFF8A4C)]),
    LinearGradient(colors: [Color(0xFF12B76A), Color(0xFF0E9384)]),
    LinearGradient(colors: [Color(0xFFF79009), Color(0xFFDC6803)]),
  ];

  @override
  Future<Catalog> loadCatalog() async {
    final config = StoreConfig.fromJson(_map(await api.get('config')));
    _refundDays = config.refundDays;

    final results = await Future.wait([
      api.get('home'),
      api.get('categories'),
      api.all('brands'),
      config.multiVendor ? api.all('vendors') : Future.value(const []),
      api.all('products', query: {'include': 'details,reviews', 'sort': 'latest'}),
      api.get('flash-sales'),
      api.get('blogs', query: {'per_page': 30}),
    ]);
    final home = _map(results[0] as Map<String, dynamic>);

    // categories: a tree; keep top level with children, index every level
    final byId = <int, Category>{};
    final parentOf = <int, int>{};
    Category readCat(Map<String, dynamic> j, int? parent) {
      final c = Category.fromJson(j);
      byId[c.id] = c;
      if (parent != null) parentOf[c.id] = parent;
      for (final child in asList(j['children'])) {
        c.children.add(readCat(asMap(child), c.id));
      }
      return c;
    }

    final categories = _list(results[1] as Map<String, dynamic>).map((j) => readCat(asMap(j), null)).toList();
    int topOf(int id) {
      var cur = id;
      for (var i = 0; i < 10 && parentOf.containsKey(cur); i++) {
        cur = parentOf[cur]!;
      }
      return cur;
    }

    final brands = (results[2] as List).map((j) => Brand.fromJson(asMap(j))).toList();
    final vendors = (results[3] as List).map((j) => Vendor.fromJson(asMap(j))).toList();
    final products = (results[4] as List).map((j) => Product.fromJson(asMap(j), topCategoryOf: topOf, refundDays: _refundDays)).toList();

    // counts the screens show
    final brandCount = <int, int>{};
    final vendorCount = <int, int>{};
    for (final p in products) {
      if (p.brandId != null) brandCount[p.brandId!] = (brandCount[p.brandId!] ?? 0) + 1;
      vendorCount[p.vendorId] = (vendorCount[p.vendorId] ?? 0) + 1;
    }
    for (final b in brands) {
      if (b.productCount == 0) b.productCount = brandCount[b.id] ?? 0;
    }
    for (final v in vendors) {
      if (v.productCount == 0) v.productCount = vendorCount[v.id] ?? 0;
    }
    final storeVendor = config.storeVendor;
    if (storeVendor != null) storeVendor.productCount = products.length;

    final flashSales = <FlashSale>[];
    final flashList = _list(results[5] as Map<String, dynamic>);
    for (var i = 0; i < flashList.length; i++) {
      flashSales.add(FlashSale.fromJson(asMap(flashList[i]), i == 0 ? AppColors.saleGradient : _bannerGradients[i % _bannerGradients.length]));
    }

    final banners = <PromoBanner>[];
    final homeBanners = asList(home['banners']);
    for (var i = 0; i < homeBanners.length; i++) {
      final b = asMap(homeBanners[i]);
      banners.add(PromoBanner(
        title: asString(b['title']),
        subtitle: asString(b['subtitle']),
        cta: 'Shop now',
        image: asString(b['image']),
        gradient: _bannerGradients[i % _bannerGradients.length],
        action: BannerAction.search,
        value: '',
      ));
    }

    return Catalog(
      config: config,
      categories: categories,
      categoryById: byId,
      brands: brands,
      vendors: vendors,
      products: products,
      banners: banners,
      flashSales: flashSales,
      blogs: _list(results[6] as Map<String, dynamic>).map((j) => BlogPost.fromJson(asMap(j))).toList(),
      popularSearches: asList(home['popular_searches']).map((e) => asString(e)).where((e) => e.isNotEmpty).toList(),
    );
  }

  @override
  Future<String> blogContent(BlogPost post) async {
    final j = _map(await api.get('blogs/${post.slug.isEmpty ? post.id : post.slug}'));
    post.content = plainText(asString(j['content']));
    return post.content;
  }

  @override
  Future<Product?> productDetail(int id, {required int Function(int) topCategoryOf}) async {
    final j = _map(await api.get('products/$id'));
    return j.isEmpty ? null : Product.fromJson(j, topCategoryOf: topCategoryOf, refundDays: _refundDays);
  }

  // ─── Auth ───────────────────────────────────────────────────────────────

  User _session(Map<String, dynamic> res) {
    final d = _map(res);
    api.setToken(asString(d['token']));
    return User.fromJson(asMap(d['user']));
  }

  @override
  Future<User> login(String email, String password) async =>
      _session(await api.post('auth/login', {'login': email, 'password': password, 'device_name': 'Vendora app'}));

  @override
  Future<User> register({required String name, required String email, required String phone, required String password}) async =>
      _session(await api.post('auth/register', {
        'name': name,
        'email': email,
        if (phone.isNotEmpty) 'phone': phone,
        'password': password,
        'password_confirmation': password,
        'device_name': 'Vendora app',
      }));

  @override
  Future<User> socialLogin(String provider) =>
      throw ApiException('Sign in with ${provider[0].toUpperCase()}${provider.substring(1)} is only available on the website. Please use your email and password.');

  @override
  Future<User> me() async => User.fromJson(_map(await api.get('auth/me')));

  @override
  Future<void> logout() async {
    try {
      if (api.hasToken) await api.post('auth/logout');
    } on ApiException {
      // already signed out on the server
    } finally {
      api.setToken(null);
    }
  }

  @override
  Future<void> sendPasswordResetCode(String email) => api.post('auth/password/forgot', {'email': email});

  @override
  Future<void> verifyResetCode(String email, String code) => api.post('auth/password/verify-code', {'email': email, 'code': code});

  @override
  Future<void> resetPassword(String email, String code, String password) => api.post('auth/password/reset', {
        'email': email,
        'code': code,
        'password': password,
        'password_confirmation': password,
      });

  @override
  Future<User> updateProfile(User user) async => User.fromJson(_map(await api.put('account/profile', {
        'name': user.name,
        'email': user.email,
        'phone': user.phone,
        if (user.gender != null) 'gender': user.gender,
        if (user.birthday != null) 'date_of_birth': user.birthday!.toIso8601String().substring(0, 10),
      })));

  @override
  Future<void> changePassword(String current, String next) => api.put('account/password', {
        'current_password': current,
        'password': next,
        'password_confirmation': next,
      });

  // ─── Cart, checkout & orders ────────────────────────────────────────────

  Map<String, dynamic> _lines(List<CartItem> items, [String? coupon]) => {
        'items': items.map((i) => i.toLine()).toList(),
        if (coupon != null && coupon.isNotEmpty) 'coupon_code': coupon,
      };

  @override
  Future<CartQuote> quote(List<CartItem> items, {String? couponCode}) async =>
      CartQuote.fromJson(_map(await api.post('cart/quote', _lines(items, couponCode))));

  @override
  Future<Coupon> validateCoupon(String code, List<CartItem> items) async {
    final q = _map(await api.post('coupons/validate', _lines(items, code.trim())));
    final c = asMap(q['coupon']);
    return Coupon(
      code: asString(c['code'], code.trim().toUpperCase()),
      title: asString(c['title'], asString(c['code'], code)),
      type: CouponType.fixed,
      value: asDouble(asMap(q['totals'])['discount'], asDouble(c['discount'])),
      minSpend: 0,
      expiresAt: asDate(c['expires_at']) ?? DateTime.now().add(const Duration(days: 1)),
    );
  }

  @override
  Future<Order> placeOrder(OrderDraft d) async {
    final address = d.address;
    final res = _map(await api.post('checkout', {
      ..._lines(d.items, d.couponCode),
      'payment_method': d.payment.id,
      if (address.id.isNotEmpty && int.tryParse(address.id) != null)
        'address_id': int.parse(address.id)
      else
        'address': {...address.toApi(), 'save': false},
      if (d.note.trim().isNotEmpty) 'note': d.note.trim(),
    }));
    return _checkoutSummary(res, paymentUrl: asString(asMap(res['payment'])['payment_url']));
  }

  /// One checkout can make one order per shop; the app shows them as one.
  Order _checkoutSummary(Map<String, dynamic> res, {String? paymentUrl}) {
    final orders = asList(res['orders']).map((o) => Order.fromJson(asMap(o))).toList();
    if (orders.isEmpty) throw ApiException('The order could not be placed. Please try again.');
    final first = orders.first;
    if (orders.length == 1) {
      first.paymentUrl = (paymentUrl ?? '').isEmpty ? null : paymentUrl;
      return first;
    }
    final t = asMap(res['totals']);
    return Order(
      code: orders.map((o) => o.code).join(', '),
      batch: asString(res['batch'], first.batch),
      date: first.date,
      status: first.status,
      items: [for (final o in orders) ...o.items],
      address: first.address,
      payment: first.payment,
      paid: orders.every((o) => o.paid),
      shippingMethod: first.shippingMethod,
      subtotal: asDouble(t['items']),
      shipping: asDouble(t['shipping']),
      discount: asDouble(t['discount']),
      tax: asDouble(t['tax']),
      grandTotal: asDouble(t['total']),
      couponCode: first.couponCode,
      note: first.note,
      history: first.history,
      paymentUrl: (paymentUrl ?? '').isEmpty ? null : paymentUrl,
    );
  }

  @override
  Future<PaymentStatus> paymentStatus(String batch) async {
    final res = _map(await api.get('checkout/$batch'));
    final state = switch (asString(res['status'])) {
      'paid' => PaymentState.paid,
      'cash_on_delivery' => PaymentState.cashOnDelivery,
      'failed' => PaymentState.failed,
      _ => PaymentState.awaitingPayment,
    };
    final url = asString(res['payment_url']);
    return PaymentStatus(state, url.isEmpty ? null : url, asList(res['orders']).map((o) => Order.fromJson(asMap(o))).toList());
  }

  @override
  Future<List<Order>> orders() async =>
      (await api.all('orders', perPage: 50, maxPages: 10)).map((o) => Order.fromJson(asMap(o))).toList();

  @override
  Future<Order> order(String code) async => Order.fromJson(_map(await api.get('orders/${Uri.encodeComponent(code)}')));

  @override
  Future<Order?> trackOrder(String code, String contact) async {
    try {
      final res = _map(await api.get('track-order', query: {'order': code.trim(), 'contact': contact.trim()}));
      return Order.fromJson(asMap(res['order']));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Order> cancelOrder(String code, String reason) async =>
      Order.fromJson(_map(await api.post('orders/${Uri.encodeComponent(code)}/cancel', {'reason': reason})));

  @override
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, required int photoCount}) async {
    RefundRequest? last;
    final text = [reason, details.trim()].where((s) => s.isNotEmpty).join('\n');
    for (final item in items) {
      last = RefundRequest.fromJson(_map(await api.post('order-items/${item.key}/refund', {'reason': text})));
      item.refundRequested = true;
    }
    if (last == null) throw ApiException('Choose at least one item.');
    return last;
  }

  @override
  Future<List<RefundRequest>> refunds() async =>
      (await api.all('refunds', perPage: 50, maxPages: 10)).map((r) => RefundRequest.fromJson(asMap(r))).toList();

  @override
  Future<void> submitReview({required Order order, required OrderItem item, required double rating, required String comment, required int photoCount, required String userName}) async {
    await api.post('order-items/${item.key}/review', {
      'product_rating': rating.round().clamp(1, 5),
      if (comment.trim().isNotEmpty) 'product_review': comment.trim(),
      'anonymous': userName == 'Anonymous',
    });
    item.reviewed = true;
  }

  // ─── Account ────────────────────────────────────────────────────────────

  @override
  Future<List<Address>> addresses() async => _list(await api.get('addresses')).map((a) => Address.fromJson(asMap(a))).toList();

  @override
  Future<Address> saveAddress(Address a) async {
    final res = a.id.isEmpty ? await api.post('addresses', a.toApi()) : await api.put('addresses/${a.id}', a.toApi());
    return Address.fromJson(_map(res));
  }

  @override
  Future<void> deleteAddress(String id) => api.delete('addresses/$id');

  @override
  Future<void> setDefaultAddress(String id) => api.post('addresses/$id/default');

  @override
  Future<List<AppNotification>> notifications() async =>
      _list(await api.get('notifications', query: {'per_page': 50})).map((n) => AppNotification.fromJson(asMap(n))).toList();

  @override
  Future<void> markNotificationRead(String id) => api.post('notifications/$id/read');

  @override
  Future<void> markAllNotificationsRead() => api.post('notifications/read-all');

  @override
  Future<void> deleteNotification(String id) => api.delete('notifications/$id');

  @override
  Future<List<SupportTicket>> tickets() async =>
      (await api.all('support-tickets', perPage: 50, maxPages: 5)).map((t) => SupportTicket.fromJson(asMap(t))).toList();

  @override
  Future<SupportTicket> ticket(String key) async => SupportTicket.fromJson(_map(await api.get('support-tickets/$key')));

  @override
  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message}) async =>
      SupportTicket.fromJson(_map(await api.post('support-tickets', {
        'subject': subject,
        'category': category,
        'priority': priority,
        if (orderCode != null && orderCode.isNotEmpty) 'order_key': orderCode,
        'message': message,
      })));

  @override
  Future<SupportTicket> replyTicket(SupportTicket t, String text) async =>
      SupportTicket.fromJson(_map(await api.post('support-tickets/${t.id}/reply', {'message': text})));

  @override
  Future<SupportTicket> setTicketStatus(SupportTicket t, TicketStatus status) async {
    final action = status == TicketStatus.closed ? 'close' : 'reopen';
    return SupportTicket.fromJson(_map(await api.post('support-tickets/${t.id}/$action')));
  }

  @override
  Future<List<Conversation>> conversations() async =>
      (await api.all('conversations', perPage: 50, maxPages: 5)).map((c) => Conversation.fromJson(asMap(c))).toList();

  @override
  Future<Conversation> conversation(String key) async => Conversation.fromJson(_map(await api.get('conversations/$key')));

  @override
  Future<Conversation> sendMessage(int vendorId, String text, {String? conversationKey}) async {
    final res = conversationKey != null && conversationKey.isNotEmpty
        ? await api.post('conversations/$conversationKey/messages', {'message': text})
        : await api.post('conversations', {'vendor_id': vendorId, 'message': text});
    return Conversation.fromJson(_map(res));
  }

  @override
  Future<void> subscribeNewsletter(String email) => api.post('newsletter', {'email': email});
}
