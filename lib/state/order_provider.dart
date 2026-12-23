import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';

class OrderProvider extends ChangeNotifier {
  final ShopRepository _repo;
  OrderProvider(this._repo);

  List<Order> orders = [];
  List<RefundRequest> refunds = [];
  bool loading = false;
  bool loaded = false;

  /// First load still running: screens show a skeleton.
  bool get waiting => loading && !loaded;
  String? error;

  Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    loading = true;
    error = null;
    // Defer: load() is often called from initState while the tree is building.
    Future.microtask(notifyListeners);
    try {
      final results = await Future.wait([_repo.orders(), _repo.refunds()]);
      final fresh = results[0] as List<Order>;
      // the list has no history: keep what an opened order already loaded
      for (final o in fresh) {
        final old = orders.where((x) => x.code == o.code && x.status == o.status).firstOrNull;
        if (old == null) continue;
        if (old.history.length > o.history.length) o.history = old.history;
        o.delivery ??= old.delivery;
      }
      orders = fresh;
      refunds = results[1] as List<RefundRequest>;
      loaded = true;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  void reset() {
    orders = [];
    refunds = [];
    loaded = false;
    notifyListeners();
  }

  /// The Returned tab also has delivered orders with a returned item: a
  /// return is asked for an item, the order itself stays delivered.
  List<Order> byStatus(OrderStatus? s) => switch (s) {
        null => orders,
        OrderStatus.returned => orders.where((o) => o.status == s || o.items.any((i) => i.refundStatus != null)).toList(),
        _ => orders.where((o) => o.status == s).toList(),
      };

  /// One request with its photos and history.
  Future<RefundRequest> refund(String id) => _repo.refund(id);
  int countWhere(bool Function(Order) f) => orders.where(f).length;

  /// Places the order. One checkout may create one order per store; the
  /// returned order sums them up (its [Order.batch] identifies the checkout).
  Future<Order> place(OrderDraft draft) async {
    final o = await _repo.placeOrder(draft);
    load(force: true);
    return o;
  }

  /// Where an online payment stands; refreshes the orders once it is paid.
  Future<PaymentStatus> paymentStatus(Order o) async {
    final s = await _repo.paymentStatus(o.batch);
    if (s.state == PaymentState.paid) {
      o.paid = true;
      load(force: true);
    }
    return s;
  }

  Future<Order> refresh(Order o) => open(o.code);

  /// The whole order from the server, also when the list does not have it.
  Future<Order> open(String code) async {
    final fresh = await _repo.order(code);
    final i = orders.indexWhere((x) => x.code == fresh.code);
    if (i >= 0) orders[i] = fresh;
    notifyListeners();
    return fresh;
  }

  Future<Order> cancel(Order o, String reason) async {
    final fresh = await _repo.cancelOrder(o.code, reason);
    final i = orders.indexWhere((x) => x.code == o.code);
    if (i >= 0) orders[i] = fresh;
    notifyListeners();
    return fresh;
  }

  Future<Order?> track(String code, [String? contact]) => _repo.trackOrder(code, contact);

  Future<RefundRequest> requestRefund(Order o, List<OrderItem> items, String reason, String details, List<Uint8List> photos) async {
    final r = await _repo.requestRefund(order: o, items: items, reason: reason, details: details, photos: photos);
    refunds = await _repo.refunds();
    notifyListeners();
    return r;
  }

  Future<void> review(Order o, OrderItem item, ReviewDraft review) async {
    await _repo.submitReview(order: o, item: item, review: review);
    notifyListeners();
  }
}
