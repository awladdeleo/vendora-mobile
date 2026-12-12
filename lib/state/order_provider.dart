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
  String? error;

  Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    loading = true;
    error = null;
    // Defer: load() is often called from initState while the tree is building.
    Future.microtask(notifyListeners);
    try {
      final results = await Future.wait([_repo.orders(), _repo.refunds()]);
      orders = results[0] as List<Order>;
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

  List<Order> byStatus(OrderStatus? s) => s == null ? orders : orders.where((o) => o.status == s).toList();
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

  Future<Order> refresh(Order o) async {
    final fresh = await _repo.order(o.code);
    final i = orders.indexWhere((x) => x.code == o.code);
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

  Future<Order?> track(String code, String contact) => _repo.trackOrder(code, contact);

  Future<RefundRequest> requestRefund(Order o, List<OrderItem> items, String reason, String details, int photos) async {
    final r = await _repo.requestRefund(order: o, items: items, reason: reason, details: details, photoCount: photos);
    refunds = await _repo.refunds();
    notifyListeners();
    return r;
  }

  Future<void> review(Order o, OrderItem item, double rating, String comment, int photos, String userName) async {
    await _repo.submitReview(order: o, item: item, rating: rating, comment: comment, photoCount: photos, userName: userName);
    notifyListeners();
  }
}
