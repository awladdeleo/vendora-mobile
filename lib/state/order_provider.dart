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

  Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    loading = true;
    // Defer: load() is often called from initState while the tree is building.
    Future.microtask(notifyListeners);
    orders = await _repo.orders();
    refunds = await _repo.refunds();
    loading = false;
    loaded = true;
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

  Future<Order> place(OrderDraft draft) async {
    final o = await _repo.placeOrder(draft);
    orders.insert(0, o);
    notifyListeners();
    return o;
  }

  Future<void> pay(Order o) async {
    await _repo.confirmPayment(o.code);
    notifyListeners();
  }

  Future<void> cancel(Order o, String reason) async {
    await _repo.cancelOrder(o.code, reason);
    notifyListeners();
  }

  Future<Order?> track(String code, String contact) => _repo.trackOrder(code, contact);

  Future<RefundRequest> requestRefund(Order o, List<OrderItem> items, String reason, String details, int photos) async {
    final r = await _repo.requestRefund(order: o, items: items, reason: reason, details: details, photoCount: photos);
    refunds.insert(0, r);
    notifyListeners();
    return r;
  }

  Future<void> review(Order o, OrderItem item, double rating, String comment, int photos, String userName) async {
    await _repo.submitReview(order: o, item: item, rating: rating, comment: comment, photoCount: photos, userName: userName);
    notifyListeners();
  }
}
