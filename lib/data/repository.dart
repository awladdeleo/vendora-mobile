import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/web_sign_in.dart';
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

  // Products are read from the server a page at a time
  Future<ProductPage> products(Map<String, dynamic> query, {int page = 1, int perPage = 10});
  Future<Product?> productDetail(Object idOrSlug);
  Future<List<Product>> relatedProducts(int id);
  Future<ReviewPage> reviews(int productId, {int page = 1, int perPage = 10, int? rating});

  // Auth
  bool get hasSession;
  set onSessionExpired(void Function()? callback);
  Future<User> login(String email, String password);
  Future<User> register({required String name, required String email, required String phone, required String password});

  /// Sign in with a code sent by SMS: send it (returns seconds until a new one may be asked for)…
  Future<int> sendOtp(String countryCode, String phone);

  /// …then check it; the account is opened on the first sign-in.
  Future<User> verifyOtp(String countryCode, String phone, String code);

  /// Sign in with 'google' or 'facebook' on the store's own sign-in page; null when the customer closed it.
  Future<User?> socialLogin(String provider);
  Future<User> me();
  Future<void> logout();

  /// Where to push this customer's notifications; null stops them.
  Future<void> setDeviceToken(String? token);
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
  Future<Uint8List> invoicePdf(String code);
  /// [contact] is the email or phone of the order; without it, one of the signed-in customer's own orders.
  Future<Order?> trackOrder(String code, [String? contact]);
  Future<Order> cancelOrder(String code, String reason);
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, List<Uint8List> photos});
  Future<List<RefundRequest>> refunds();
  Future<RefundRequest> refund(String id);

  /// The live and upcoming flash sales, fresh from the server.
  Future<List<FlashSale>> flashSales();
  Future<void> submitReview({required Order order, required OrderItem item, required ReviewDraft review});

  // Account
  Future<List<Address>> addresses();
  Future<Address> saveAddress(Address address);
  Future<void> deleteAddress(String id);
  Future<void> setDefaultAddress(String id);
  Future<NotificationPage> notifications({int page, int perPage, NotificationTab tab});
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
  final WebSignIn webSignIn;
  ApiShopRepository(this.api, {this.webSignIn = openWebSignIn});

  int _refundDays = 0;
  int Function(int) _topCategoryOf = (id) => id;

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

  static List<Gradient> get _bannerGradients => [
    AppColors.brandGradient,
    const LinearGradient(colors: [Color(0xFFFF6B9A), Color(0xFFFF8A4C)]),
    const LinearGradient(colors: [Color(0xFF12B76A), Color(0xFF0E9384)]),
    const LinearGradient(colors: [Color(0xFFF79009), Color(0xFFDC6803)]),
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

    _topCategoryOf = topOf;

    final brands = (results[2] as List).map((j) => Brand.fromJson(asMap(j))).toList();
    final vendors = (results[3] as List).map((j) => Vendor.fromJson(asMap(j))).toList();
    final flashSales = _flashSales(results[4] as Map<String, dynamic>);

    // the website's main slider: its slides at the images' own shape, plus its ads
    Gradient shade(int i) => _bannerGradients[i % _bannerGradients.length];
    final sliderJson = asMap(home['slider']);
    final slideList = sliderJson.isNotEmpty ? asList(sliderJson['slides']) : asList(home['banners']);
    final banners = [for (var i = 0; i < slideList.length; i++) PromoBanner.fromJson(asMap(slideList[i]), shade(i))];
    final ads = asList(sliderJson['ads']);
    final ratio = asDouble(sliderJson['aspect_ratio']);
    final slider = banners.isEmpty
        ? null
        : HomeSlider(
            type: asString(sliderJson['type']),
            aspectRatio: ratio > 0 ? ratio : (banners.first.aspectRatio ?? 2.4),
            slides: banners,
            ads: [for (var i = 0; i < ads.length; i++) PromoBanner.fromJson(asMap(ads[i]), shade(i + 1))],
          );

    int? idOf(Object? v) => v == null ? null : asInt(v);
    final sections = [
      for (final s in asList(home['sections']).map(asMap))
        HomeSection(
          asString(s['type']),
          title: asString(s['title']),
          ids: asList(s['ids']).map((e) => asInt(e)).toList(),
          categoryId: idOf(s['category_id']),
          flashSaleId: idOf(s['flash_sale_id']),
          banners: [for (final (i, b) in asList(s['banners']).indexed) PromoBanner.fromJson({...asMap(b), 'title': ''}, shade(i))],
          features: [for (final f in asList(s['items']).map(asMap)) (asString(f['title']), asString(f['subtitle']))],
        ),
    ];

    // only the products the home page shows; the rest come as they are browsed
    final first = await Future.wait([
      products({'sort': 'latest'}, perPage: 20),
      products({'sort': 'popular'}, perPage: 30),
    ]);
    final wanted = <int>{
      for (final s in sections)
        if (s.type == 'products' || s.type == 'flash_sale') ...s.ids,
      for (final f in flashSales) ...f.productIds.take(4),
    }..removeAll([...first[0].items, ...first[1].items].map((p) => p.id));
    final referenced = await _byIds(wanted.toList());
    if (config.storeVendor case final v?) v.productCount = first[0].total;

    return Catalog(
      config: config,
      sections: sections,
      categories: categories,
      categoryById: byId,
      brands: brands,
      vendors: vendors,
      products: [...first[0].items, ...first[1].items, ...referenced],
      latest: first[0].items,
      popular: first[1].items,
      totalProducts: first[0].total,
      banners: banners,
      slider: slider,
      flashSales: flashSales,
      blogs: _list(results[5] as Map<String, dynamic>).map((j) => BlogPost.fromJson(asMap(j))).toList(),
      popularSearches: asList(home['popular_searches']).map((e) => asString(e)).where((e) => e.isNotEmpty).toList(),
    );
  }

  @override
  Future<String> blogContent(BlogPost post) async {
    final j = _map(await api.get('blogs/${post.slug.isEmpty ? post.id : post.slug}'));
    post.content = asString(j['content']);
    return post.content;
  }

  Product _product(Object? j) => Product.fromJson(asMap(j), topCategoryOf: _topCategoryOf, refundDays: _refundDays);

  @override
  Future<ProductPage> products(Map<String, dynamic> query, {int page = 1, int perPage = 10}) async {
    final res = await api.get('products', query: {'include': 'details', ...query, 'page': page, 'per_page': perPage});
    final meta = asMap(res['meta']);
    final f = asMap(meta['facets']);
    Set<int> set(Object? v) => asList(v).map((e) => asInt(e)).toSet();
    final items = _list(res).map(_product).toList();
    return ProductPage(
      items: items,
      page: page,
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total'], items.length),
      facets: f.isEmpty
          ? null
          : ProductFacets(
              priceMin: asDouble(f['price_min']),
              priceMax: asDouble(f['price_max']),
              brandIds: set(f['brand_ids']),
              vendorIds: set(f['vendor_ids']),
              categoryIds: set(f['category_ids']),
            ),
    );
  }

  Future<List<Product>> _byIds(List<int> ids) async {
    final out = <Product>[];
    for (var i = 0; i < ids.length; i += 100) {
      final chunk = ids.skip(i).take(100).toList();
      out.addAll((await products({'ids': chunk}, perPage: 100)).items);
    }
    return out;
  }

  @override
  Future<Product?> productDetail(Object idOrSlug) async {
    try {
      final j = _map(await api.get('products/${Uri.encodeComponent('$idOrSlug')}'));
      return j.isEmpty ? null : _product(j);
    } on ApiException {
      return null;
    }
  }

  @override
  Future<List<Product>> relatedProducts(int id) async =>
      _list(await api.get('products/$id/related', query: {'per_page': 12})).map(_product).toList();

  @override
  Future<ReviewPage> reviews(int productId, {int page = 1, int perPage = 10, int? rating}) async {
    final res = await api.get('products/$productId/reviews', query: {'page': page, 'per_page': perPage, 'rating': rating});
    final meta = asMap(res['meta']);
    final stars = asMap(meta['stars']);
    return ReviewPage(
      items: _list(res).map((j) => Review.fromJson(asMap(j))).toList(),
      page: page,
      lastPage: asInt(meta['last_page'], 1),
      average: asDouble(meta['average']),
      count: asInt(meta['count']),
      stars: {for (var s = 1; s <= 5; s++) s: asInt(stars['$s'])},
    );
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
  Future<int> sendOtp(String countryCode, String phone) async {
    final res = _map(await api.post('auth/otp/send', {'country_code': countryCode, 'phone': phone}));
    return asInt(res['resend_in'], 60);
  }

  @override
  Future<User> verifyOtp(String countryCode, String phone, String code) async => _session(await api.post('auth/otp/verify', {
        'country_code': countryCode,
        'phone': phone,
        'otp_code': code,
        'device_name': 'Vendora app',
      }));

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
  Future<User?> socialLogin(String provider) async {
    final failed = ApiException('The sign-in did not finish. Please try again.');
    final secret = SignInSecret();
    final Uri? back;
    try {
      back = await webSignIn(api.page('login/$provider', {'app_challenge': secret.challenge}));
    } catch (_) {
      throw failed; // no browser on the phone
    }
    if (back == null) return null;
    final message = back.queryParameters['error'] ?? '';
    if (message.isNotEmpty) throw ApiException(message);
    final code = back.queryParameters['code'] ?? '';
    if (code.isEmpty) throw failed;
    return _session(await api.post('auth/social', {'code': code, 'verifier': secret.verifier, 'device_name': 'Vendora app'}));
  }

  @override
  Future<User> me() async => User.fromJson(_map(await api.get('auth/me')));

  @override
  Future<void> setDeviceToken(String? token) async {
    if (api.hasToken) await api.post('account/device-token', {'token': token});
  }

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
  Future<Uint8List> invoicePdf(String code) => api.bytes('orders/${Uri.encodeComponent(code)}/invoice');

  @override
  Future<Order> order(String code) async => Order.fromJson(_map(await api.get('orders/${Uri.encodeComponent(code)}')));

  @override
  Future<Order?> trackOrder(String code, [String? contact]) async {
    // as it may be typed: "# ord-123" is ORD-123
    final number = code.replaceAll(RegExp(r'[\s#]'), '').toUpperCase();
    try {
      if (contact == null) return await order(number);
      final res = _map(await api.post('track-order', {'order': number, 'contact': contact.trim()}));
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
  Future<RefundRequest> requestRefund({required Order order, required List<OrderItem> items, required String reason, required String details, List<Uint8List> photos = const []}) async {
    RefundRequest? last;
    final text = [reason, details.trim()].where((s) => s.isNotEmpty).join('\n');
    for (final item in items) {
      last = RefundRequest.fromJson(_map(await api.upload('order-items/${item.key}/refund', {'reason': text}, files: {'images[]': photos})));
      item.refundRequested = true;
    }
    if (last == null) throw ApiException('Choose at least one item.');
    return last;
  }

  List<FlashSale> _flashSales(Map<String, dynamic> res) {
    final list = _list(res);
    return [
      for (var i = 0; i < list.length; i++)
        FlashSale.fromJson(asMap(list[i]), i == 0 ? AppColors.saleGradient : _bannerGradients[i % _bannerGradients.length]),
    ];
  }

  @override
  Future<List<FlashSale>> flashSales() async => _flashSales(await api.get('flash-sales'));

  @override
  Future<RefundRequest> refund(String id) async {
    final j = Map<String, dynamic>.of(_map(await api.get('refunds/$id')));
    j['photos'] = [for (final u in asList(j['photos'])) api.onServer(asString(u))];
    return RefundRequest.fromJson(j);
  }

  @override
  Future<List<RefundRequest>> refunds() async =>
      (await api.all('refunds', perPage: 50, maxPages: 10)).map((r) => RefundRequest.fromJson(asMap(r))).toList();

  @override
  Future<void> submitReview({required Order order, required OrderItem item, required ReviewDraft review}) async {
    await api.upload('order-items/${item.key}/review', review.toApi(), files: {'images[]': review.photos});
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
  Future<NotificationPage> notifications({int page = 1, int perPage = 10, NotificationTab tab = NotificationTab.all}) async {
    final res = await api.get('notifications', query: {
      'page': page,
      'per_page': perPage,
      if (tab == NotificationTab.unread) 'unread': 1 else if (tab != NotificationTab.all) 'group': tab.name,
    });
    final items = _list(res).map((n) => AppNotification.fromJson(asMap(n))).toList();
    final meta = asMap(res['meta']);
    return (
      items: items,
      more: page < asInt(meta['last_page'], 1),
      unread: asInt(meta['unread'], items.where((n) => !n.read).length),
    );
  }

  @override
  Future<void> markNotificationRead(String id) async => await api.post('notifications/$id/read');

  @override
  Future<void> markAllNotificationsRead() async => await api.post('notifications/read-all');

  @override
  Future<void> deleteNotification(String id) async => await api.delete('notifications/$id');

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
