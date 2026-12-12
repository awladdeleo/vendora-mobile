import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../data/mock_catalog.dart';
import '../data/models.dart';
import '../data/repository.dart';

class CartTotals {
  final double subtotal;
  final double shipping;
  final double discount;
  final double tax;
  final int shipments;
  final bool freeShippingApplied;
  const CartTotals({
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.tax,
    required this.shipments,
    required this.freeShippingApplied,
  });
  double get total => max(0, subtotal + shipping + tax - discount);
}

class CartProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;
  CartProvider(this._repo, this._prefs);

  final List<CartItem> items = [];
  Coupon? coupon;

  int get count => items.fold(0, (s, i) => s + i.qty);
  bool get isEmpty => items.isEmpty;
  List<CartItem> get selected => items.where((i) => i.selected).toList();
  bool get allSelected => items.isNotEmpty && items.every((i) => i.selected);

  /// Restores the saved cart once the catalog is loaded.
  void restore(Catalog catalog) {
    if (items.isNotEmpty) return;
    final raw = _prefs.getString('cart');
    if (raw == null) return;
    for (final j in (jsonDecode(raw) as List)) {
      final p = catalog.product(j['id']);
      if (p == null) continue;
      items.add(CartItem(product: p, qty: j['qty'], options: Map<String, String>.from(j['options']), selected: j['selected'] ?? true));
    }
    notifyListeners();
  }

  void _save() {
    _prefs.setString('cart', jsonEncode(items.map((i) => i.toJson()).toList()));
    notifyListeners();
  }

  int quantityOf(Product p) => items.where((i) => i.product.id == p.id).fold(0, (s, i) => s + i.qty);

  /// Adds an item; returns false if stock is insufficient.
  bool add(Product p, {int qty = 1, Map<String, String>? options}) {
    final opts = options ?? p.defaultOptions;
    final probe = CartItem(product: p, qty: qty, options: opts);
    final existing = items.where((i) => i.key == probe.key).firstOrNull;
    final newQty = (existing?.qty ?? 0) + qty;
    if (newQty > p.stock) return false;
    if (existing != null) {
      existing.qty = newQty;
      existing.selected = true;
    } else {
      items.insert(0, probe);
    }
    _save();
    return true;
  }

  void setQty(CartItem item, int qty) {
    if (qty <= 0) {
      remove(item);
      return;
    }
    item.qty = min(qty, item.product.stock);
    _revalidateCoupon();
    _save();
  }

  void remove(CartItem item) {
    items.remove(item);
    _revalidateCoupon();
    _save();
  }

  void restoreItem(CartItem item, int index) {
    items.insert(min(index, items.length), item);
    _save();
  }

  void toggle(CartItem item) {
    item.selected = !item.selected;
    _revalidateCoupon();
    _save();
  }

  void selectAll(bool v) {
    for (final i in items) {
      i.selected = v;
    }
    _revalidateCoupon();
    _save();
  }

  /// Used by "Buy now": only this product's lines go to checkout.
  void selectOnly(int productId) {
    for (final i in items) {
      i.selected = i.product.id == productId;
    }
    _revalidateCoupon();
    _save();
  }

  void removeSelected() {
    items.removeWhere((i) => i.selected);
    coupon = null;
    _save();
  }

  void clear() {
    items.clear();
    coupon = null;
    _save();
  }

  // ─── Grouping & totals ──────────────────────────────────────────────────

  /// Items grouped by store (vendorId). In single-vendor mode everything is
  /// one group keyed `0`.
  Map<int, List<CartItem>> groups({required bool multiVendor, bool onlySelected = false}) {
    final src = onlySelected ? selected : items;
    final out = <int, List<CartItem>>{};
    for (final i in src) {
      out.putIfAbsent(multiVendor ? i.product.vendorId : 0, () => []).add(i);
    }
    return out;
  }

  Map<int, double> vendorSubtotals() {
    final out = <int, double>{};
    for (final i in selected) {
      out[i.product.vendorId] = (out[i.product.vendorId] ?? 0) + i.total;
    }
    return out;
  }

  double get selectedSubtotal => selected.fold(0, (s, i) => s + i.total);

  double get savings => selected.fold(0, (s, i) => s + (i.product.originalPrice(options: i.options) - i.unitPrice) * i.qty);

  CartTotals totals({required bool multiVendor, ShippingMethod? shippingMethod}) {
    final method = shippingMethod ?? ShippingMethod.all.first;
    final g = groups(multiVendor: multiVendor, onlySelected: true);
    final subtotal = selectedSubtotal;
    var shipping = 0.0;
    for (final items in g.values) {
      final groupTotal = items.fold<double>(0, (s, i) => s + i.total);
      final allFree = items.every((i) => i.product.freeShipping);
      if (method.id == 'pickup') continue;
      if (method.id == 'standard' && (groupTotal >= AppConfig.freeShippingThreshold || allFree)) continue;
      shipping += method.fee;
    }
    var discount = 0.0;
    var freeShip = false;
    final c = coupon;
    if (c != null) {
      final base = c.vendorId == null ? subtotal : (vendorSubtotals()[c.vendorId] ?? 0);
      switch (c.type) {
        case CouponType.percent:
          discount = base * c.value / 100;
          if (c.maxDiscount != null) discount = min(discount, c.maxDiscount!);
        case CouponType.fixed:
          discount = min(c.value, base);
        case CouponType.freeShipping:
          freeShip = true;
          shipping = 0;
      }
    }
    final tax = double.parse((max(0.0, subtotal - discount) * AppConfig.vatRate).toStringAsFixed(2));
    return CartTotals(subtotal: subtotal, shipping: shipping, discount: discount, tax: tax, shipments: g.length, freeShippingApplied: freeShip);
  }

  // ─── Coupons ────────────────────────────────────────────────────────────
  Future<Coupon> applyCoupon(String code) async {
    final c = await _repo.validateCoupon(code, subtotal: selectedSubtotal, vendorSubtotals: vendorSubtotals());
    coupon = c;
    notifyListeners();
    return c;
  }

  void removeCoupon() {
    coupon = null;
    notifyListeners();
  }

  void _revalidateCoupon() {
    final c = coupon;
    if (c == null) return;
    final base = c.vendorId == null ? selectedSubtotal : (vendorSubtotals()[c.vendorId] ?? 0);
    if (base < c.minSpend || base == 0) coupon = null;
  }

  /// Removes purchased items after a successful order.
  void removePurchased(List<CartItem> purchased) {
    items.removeWhere(purchased.contains);
    coupon = null;
    _save();
  }
}
