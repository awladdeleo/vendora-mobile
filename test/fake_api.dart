import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/data/api_client.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';

/// Responses captured from the Laravel API (`test/fixtures`), served by a
/// fake HTTP client so tests run without a server.
Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map<String, dynamic>;

/// A repository over a fake server. [requests] records what the app sent.
class FakeApi {
  final List<http.Request> requests = [];

  /// Newest first; null for the single one of the fixture.
  List<Map<String, dynamic>>? notifications;
  final List<String> sentCodes = []; // phone numbers a sign-in code was sent to
  final Map<String, dynamic> account = fixture('account');

  /// What `GET refunds/{id}` answers; the list's request when null.
  Map<String, dynamic>? refundDetail;

  /// What `GET flash-sales` answers; the fixture when null.
  List<Map<String, dynamic>>? flashSales;
  /// Google and Facebook sign-in are on in the admin.
  bool googleLogin = false;

  /// The link the browser comes back with; null = the customer closed it.
  Uri? Function(Uri page) browser = (_) => null;
  late final ApiShopRepository repo;

  static Future<FakeApi> create({bool googleLogin = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final api = FakeApi()..googleLogin = googleLogin;
    api.repo = ApiShopRepository(ApiClient(prefs, baseUrl: 'http://shop.test/api/v1', client: MockClient(api._handle)), webSignIn: (page) async => api.browser(page));
    return api;
  }

  Map<String, dynamic> get _order => account['order'] as Map<String, dynamic>;

  http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  Map<String, dynamic> _page(List<dynamic> data) => {'data': data, 'links': {}, 'meta': {'current_page': 1, 'last_page': 1}};

  late final List<Map<String, dynamic>> _allProducts = (fixture('products')['data'] as List).cast<Map<String, dynamic>>();

  /// `GET /products` as the API answers it: filtered, sorted and paged.
  Map<String, dynamic> _products(Map<String, String> q) {
    Set<String>? set(String key) => q[key]?.split(',').toSet();
    final ids = set('ids'), brands = set('brand'), vendors = set('vendor');
    final sale = q['flash_sale'] == null
        ? null
        : (fixture('flash-sales')['data'] as List).cast<Map>().where((f) => '${f['id']}' == q['flash_sale']).expand((f) => f['product_ids'] as List).toSet();
    final found = _allProducts.where((p) {
      final category = q['category'];
      if (category != null &&
          !((p['category_ids'] as List?)?.any((c) => '$c' == category) ?? false) &&
          '${(p['category'] as Map?)?['id']}' != category &&
          '${(p['category'] as Map?)?['parent_id']}' != category) {
        return false;
      }
      if (ids != null && !ids.contains('${p['id']}')) return false;
      if (brands != null && !brands.contains('${(p['brand'] as Map?)?['id']}')) return false;
      if (vendors != null && !vendors.contains('${(p['vendor'] as Map?)?['id']}')) return false;
      if (sale != null && !sale.contains(p['id'])) return false;
      final words = q['q']?.toLowerCase();
      return words == null || '${p['name']}'.toLowerCase().contains(words);
    }).toList();
    if (q['sort'] == 'popular') found.sort((a, b) => (b['sold'] as num).compareTo(a['sold'] as num));

    final perPage = int.parse(q['per_page'] ?? '12');
    final page = int.parse(q['page'] ?? '1');
    Set<Object?> ofAll(Object? Function(Map<String, dynamic>) read) => {for (final p in found) read(p)}..remove(null);
    return {
      'data': found.skip((page - 1) * perPage).take(perPage).toList(),
      'meta': {
        'current_page': page,
        'last_page': found.isEmpty ? 1 : (found.length / perPage).ceil(),
        'total': found.length,
        if (q['facets'] == '1')
          'facets': {
            'price_min': found.fold<num>(1e9, (m, p) => (p['price'] as num) < m ? p['price'] as num : m),
            'price_max': found.fold<num>(0, (m, p) => (p['price'] as num) > m ? p['price'] as num : m),
            'brand_ids': ofAll((p) => (p['brand'] as Map?)?['id']).toList(),
            'vendor_ids': ofAll((p) => (p['vendor'] as Map?)?['id']).toList(),
            'category_ids': {for (final p in found) ...(p['category_ids'] as List? ?? const [])}.toList(),
          },
      },
    };
  }

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    final path = r.url.path.replaceFirst('/api/v1/', '');
    final multipart = (r.headers['content-type'] ?? '').startsWith('multipart/');
    final body = r.body.isEmpty || multipart ? <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    final m = r.method;

    if (m == 'GET') {
      switch (path) {
        case 'flash-sales' when flashSales != null:
          return _json({'data': flashSales});
        case 'config' when googleLogin:
          return _json({'data': {...fixture('config')['data'] as Map, 'social_login': {'google': true, 'facebook': true}}});
        case 'config' || 'home' || 'categories' || 'brands' || 'vendors' || 'flash-sales' || 'blogs':
          return _json(fixture(path));
        case 'auth/me' || 'account/profile':
          return _json({'data': account['user']});
        case 'orders':
          return _json(_page([_order]));
        case 'refunds':
          return _json(_page([account['refund']]));
        case 'addresses':
          return _json({'data': [account['address']]});
        case 'notifications':
          final q = r.url.queryParameters;
          final tab = NotificationTab.values.firstWhere(
            (t) => q['unread'] == '1' ? t == NotificationTab.unread : t.name == q['group'],
            orElse: () => NotificationTab.all,
          );
          final all = notifications ?? [account['notification'] as Map<String, dynamic>];
          final rows = all.where((n) => tab.matches(AppNotification.fromJson(n))).toList();
          final per = int.parse(q['per_page']!), page = int.parse(q['page']!);
          return _json({
            'data': rows.skip((page - 1) * per).take(per).toList(),
            'meta': {'current_page': page, 'last_page': rows.isEmpty ? 1 : (rows.length / per).ceil(), 'unread': all.where((n) => n['read'] != true).length},
          });
        case 'support-tickets':
          return _json(_page([account['ticket']]));
        case 'conversations':
          return _json(_page([account['conversation']]));
      }
      if (path == 'products') return _json(_products(r.url.queryParameters));
      if (path.startsWith('products/')) {
        final parts = path.split('/');
        final product = _allProducts.where((p) => '${p['id']}' == parts[1] || p['slug'] == parts[1]).firstOrNull;
        if (product == null) return _json({'message': 'Not found.'}, 404);
        if (parts.length == 2) return _json({'data': product});
        if (parts[2] == 'related') return _json({'data': _allProducts.where((p) => p != product).take(12).toList()});
        final reviews = (product['reviews'] as List?) ?? const [];
        return _json({
          'data': reviews,
          'meta': {'current_page': 1, 'last_page': 1, 'average': product['rating'], 'count': reviews.length, 'stars': {'5': reviews.length}},
        });
      }
      if (path.startsWith('support-tickets/')) return _json({'data': account['ticket']});
      if (path.startsWith('conversations/')) return _json({'data': account['conversation']});
      if (path.startsWith('refunds/')) return _json({'data': refundDetail ?? account['refund']});
      if (path.startsWith('orders/')) return path.contains('NOPE') ? _json({'message': 'Not found'}, 404) : _json({'data': _order});
      if (path.startsWith('blogs/')) return _json({'data': {...(fixture('blogs')['data'] as List).first as Map, 'content': '<p>Full article.</p>'}});
      if (path.startsWith('checkout/')) return _json({'data': {'batch': path.split('/').last, 'status': 'paid', 'payment_url': null, 'orders': [_order]}});
    }

    if (m == 'POST') {
      switch (path) {
        case 'auth/login':
          if (body['password'] != 'secret123') {
            return _json({'message': 'These credentials do not match our records.', 'errors': {'login': ['These credentials do not match our records.']}}, 422);
          }
          return _json({'data': {'token': '1|test-token', 'token_type': 'Bearer', 'user': account['user']}});
        case 'track-order':
          return '#${body['order']}' == '${_order['key']}'.replaceFirst(RegExp('^#?'), '#')
              ? _json({'data': {'order': _order, 'steps': []}})
              : _json({'message': 'We couldn\'t find an order with those details.'}, 404);
        case 'auth/logout':
          return _json({'message': 'You have been signed out.'});
        case 'auth/register':
          if (body['email'] == 'taken@example.com') {
            return _json({'message': 'An account with this e-mail already exists.', 'errors': {'email': ['An account with this e-mail already exists.']}}, 422);
          }
          return _json({'data': {'token': '2|new-token', 'token_type': 'Bearer', 'user': {...account['user'] as Map, 'name': body['name'], 'email': body['email']}}}, 201);
        case 'auth/social':
          return _json({'data': {'token': '4|google-token', 'token_type': 'Bearer', 'user': account['user']}});
        case 'auth/otp/send':
          sentCodes.add('${body['country_code']}${body['phone']}');
          return _json({'data': {'expires_in': 300, 'resend_in': 60}, 'message': 'We sent a 6-digit code to your phone.'});
        case 'auth/otp/verify':
          if (body['otp_code'] != '123456') {
            return _json({'message': 'That code is not right.', 'errors': {'otp_code': ['That code is not right. 4 tries left.']}}, 422);
          }
          return _json({'data': {'token': '3|otp-token', 'token_type': 'Bearer', 'user': account['user']}});
        case 'cart/quote' || 'coupons/validate':
          final items = (body['items'] as List).cast<Map<String, dynamic>>();
          final subtotal = items.fold<double>(0, (s, i) => s + 100.0 * (i['quantity'] as int));
          final coupon = body['coupon_code'];
          if (path == 'coupons/validate' && coupon != 'SAVE10') {
            return _json({'message': 'Invalid coupon.', 'errors': {'coupon_code': ['Invalid coupon.']}}, 422);
          }
          final discount = coupon == 'SAVE10' ? subtotal * 0.1 : 0.0;
          return _json({
            'data': {
              'items': [
                for (final i in items)
                  if (_allProducts.where((p) => p['id'] == i['product_id']).firstOrNull case final p?)
                    {'product_id': p['id'], 'quantity': i['quantity'], 'subtotal': 100.0 * (i['quantity'] as int), 'shipping': 30, 'vendor': p['vendor']},
              ],
              'removed': [],
              'coupon': coupon == 'SAVE10' ? {'code': 'SAVE10', 'discount': discount} : null,
              'coupon_error': coupon != null && coupon != 'SAVE10' ? 'Invalid coupon.' : null,
              'totals': {'subtotal': subtotal, 'discount': discount, 'tax': 10, 'shipping': 60, 'total': subtotal - discount + 70},
              'cash_on_delivery': true,
              'payment_methods': (fixture('config')['data'] as Map)['payment_methods'],
            }
          });
        case 'checkout':
          final cod = body['payment_method'] == 'cash on delivery';
          return _json({
            'message': 'Your order has been placed.',
            'data': {
              'batch': 'batch-1',
              'payment': {'method': body['payment_method'], 'status': cod ? 'cash_on_delivery' : 'awaiting_payment', 'payment_url': cod ? null : 'http://shop.test/app-pay/batch-1?signature=x'},
              'totals': _order['totals'],
              'orders': [{..._order, 'status': 'Pending', 'payment_status': 'Unpaid', 'can_cancel': true}],
            }
          }, 201);
      }
      if (path.startsWith('order-items/') && path.endsWith('/review')) {
        return _json({'message': 'Thank you! Your review has been submitted.', 'data': {'id': 1}}, 201);
      }
      if (path.endsWith('/cancel')) return _json({'data': {..._order, 'status': 'Cancelled', 'can_cancel': false}});
    }

    return _json({'message': 'The requested resource was not found.'}, 404);
  }
}
