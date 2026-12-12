import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/data/api_client.dart';
import 'package:vendora/data/repository.dart';

/// Responses captured from the Laravel API (`test/fixtures`), served by a
/// fake HTTP client so tests run without a server.
Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map<String, dynamic>;

/// A repository over a fake server. [requests] records what the app sent.
class FakeApi {
  final List<http.Request> requests = [];
  final Map<String, dynamic> account = fixture('account');
  late final ApiShopRepository repo;

  static Future<FakeApi> create() async {
    final prefs = await SharedPreferences.getInstance();
    final api = FakeApi();
    api.repo = ApiShopRepository(ApiClient(prefs, baseUrl: 'http://shop.test/api/v1', client: MockClient(api._handle)));
    return api;
  }

  Map<String, dynamic> get _order => account['order'] as Map<String, dynamic>;

  http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  Map<String, dynamic> _page(List<dynamic> data) => {'data': data, 'links': {}, 'meta': {'current_page': 1, 'last_page': 1}};

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    final path = r.url.path.replaceFirst('/api/v1/', '');
    final body = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    final m = r.method;

    if (m == 'GET') {
      switch (path) {
        case 'config' || 'home' || 'categories' || 'brands' || 'vendors' || 'products' || 'flash-sales' || 'blogs':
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
          return _json(_page([account['notification']]));
        case 'support-tickets':
          return _json(_page([account['ticket']]));
        case 'conversations':
          return _json(_page([account['conversation']]));
      }
      if (path.startsWith('support-tickets/')) return _json({'data': account['ticket']});
      if (path.startsWith('conversations/')) return _json({'data': account['conversation']});
      if (path.startsWith('orders/')) return _json({'data': _order});
      if (path.startsWith('blogs/')) return _json({'data': {...(fixture('blogs')['data'] as List).first as Map, 'content': '<p>Full article.</p>'}});
      if (path.startsWith('checkout/')) return _json({'data': {'batch': path.split('/').last, 'status': 'paid', 'payment_url': null, 'orders': [_order]}});
      if (path == 'track-order') {
        return r.url.queryParameters['order'] == _order['key']
            ? _json({'data': {'order': _order, 'steps': []}})
            : _json({'message': 'We couldn\'t find an order with those details.'}, 404);
      }
    }

    if (m == 'POST') {
      switch (path) {
        case 'auth/login':
          if (body['password'] != 'secret123') {
            return _json({'message': 'These credentials do not match our records.', 'errors': {'login': ['These credentials do not match our records.']}}, 422);
          }
          return _json({'data': {'token': '1|test-token', 'token_type': 'Bearer', 'user': account['user']}});
        case 'auth/logout':
          return _json({'message': 'You have been signed out.'});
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
              'items': [],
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
      if (path.endsWith('/cancel')) return _json({'data': {..._order, 'status': 'Cancelled', 'can_cancel': false}});
    }

    return _json({'message': 'The requested resource was not found.'}, 404);
  }
}
