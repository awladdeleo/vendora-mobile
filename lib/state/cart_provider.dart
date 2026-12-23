import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/repository.dart';

class CartTotals {
  final double subtotal;
  final double shipping;
  final double discount;
  final double tax;
  final int shipments;
  final bool freeShippingApplied;
  final bool fromServer;
  final double? serverTotal;
  const CartTotals({
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.tax,
    required this.shipments,
    required this.freeShippingApplied,
    this.fromServer = false,
    this.serverTotal,
  });
  double get total => serverTotal ?? max(0, subtotal + shipping + tax - discount);
}

/// The cart lives on the device; the server prices it (`POST /cart/quote`)
/// for checkout. Until a quote arrives the totals are a local estimate from
/// each product's delivery charge and tax rate.
class CartProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;
  CartProvider(this._repo, this._prefs);

  final List<CartItem> items = [];
  Coupon? coupon;

  /// The server's price for the current selection (null when out of date).
  CartQuote? quote;
  bool quoting = false;
  String? quoteError;

  int get count => items.fold(0, (s, i) => s + i.qty);
  bool get isEmpty => items.isEmpty;
  List<CartItem> get selected => items.where((i) => i.selected).toList();
  bool get allSelected => items.isNotEmpty && items.every((i) => i.selected);

  /// The products of the saved cart, to fetch before [restore].
  List<int> get savedIds {
    try {
      return [for (final j in jsonDecode(_prefs.getString('cart') ?? '[]') as List) (j as Map)['id'] as int];
    } catch (_) {
      return const [];
    }
  }

  /// Restores the saved cart once the catalog is loaded.
  void restore(Catalog catalog) {
    if (items.isNotEmpty) return;
    final raw = _prefs.getString('cart');
    if (raw == null) return;
    try {
      for (final j in (jsonDecode(raw) as List)) {
        final p = catalog.product(j['id']);
        if (p == null) continue;
        final options = Map<String, String>.from(j['options']);
        // a saved choice the product no longer offers falls back to the default
        final valid = !p.isVariable || p.variationFor(options) != null;
        items.add(CartItem(product: p, qty: j['qty'], options: valid ? options : p.defaultOptions, selected: j['selected'] ?? true));
      }
    } catch (_) {
      _prefs.remove('cart');
    }
    notifyListeners();
  }

  void _save() {
    quote = null;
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
    if (newQty > p.stockFor(opts)) return false;
    if (p.maxOrderQty != null && newQty > p.maxOrderQty!) return false;
    if (existing != null) {
      existing.qty = newQty;
      existing.selected = true;
    } else {
      items.insert(0, probe);
    }
    _couponChanged();
    _save();
    return true;
  }

  int maxQty(CartItem item) => min(item.stock, item.product.maxOrderQty ?? 1000);

  void setQty(CartItem item, int qty) {
    if (qty <= 0) {
      remove(item);
      return;
    }
    item.qty = min(qty, maxQty(item));
    _couponChanged();
    _save();
  }

  void remove(CartItem item) {
    items.remove(item);
    _couponChanged();
    _save();
  }

  void restoreItem(CartItem item, int index) {
    items.insert(min(index, items.length), item);
    _save();
  }

  void toggle(CartItem item) {
    item.selected = !item.selected;
    _couponChanged();
    _save();
  }

  void selectAll(bool v) {
    for (final i in items) {
      i.selected = v;
    }
    _couponChanged();
    _save();
  }

  /// Used by "Buy now": only this product's lines go to checkout.
  void selectOnly(int productId) {
    for (final i in items) {
      i.selected = i.product.id == productId;
    }
    _couponChanged();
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

  double get selectedSubtotal => selected.fold(0, (s, i) => s + i.total);

  double get savings => selected.fold(0, (s, i) => s + max(0, i.product.originalPrice(options: i.options) - i.unitPrice) * i.qty);

  double _shippingOf(CartItem i) {
    final p = i.product;
    if (p.freeShipping) return 0;
    return p.shippingPerItem ? p.shippingCharge * i.qty : p.shippingCharge;
  }

  /// What the selected items of one store (a key of [groups]) cost, and their delivery: the
  /// server's amounts when a fresh quote exists, otherwise a local estimate.
  StoreTotals storeTotals(int vendorId) {
    final q = quote;
    // single-vendor mode: the one group is the whole order
    if (vendorId == 0 && q != null) return (subtotal: q.subtotal, shipping: q.shipping);
    final fromServer = q?.stores[vendorId];
    if (fromServer != null) return fromServer;
    final mine = selected.where((i) => vendorId == 0 || i.product.vendorId == vendorId);
    return (subtotal: mine.fold(0.0, (s, i) => s + i.total), shipping: mine.fold(0.0, (s, i) => s + _shippingOf(i)));
  }

  /// Server totals when a fresh quote exists, otherwise a local estimate.
  CartTotals totals({required bool multiVendor, ShippingMethod? shippingMethod}) {
    final g = groups(multiVendor: multiVendor, onlySelected: true);
    final q = quote;
    if (q != null) {
      return CartTotals(
        subtotal: q.subtotal,
        shipping: q.shipping,
        discount: q.discount,
        tax: q.tax,
        shipments: g.length,
        freeShippingApplied: false,
        fromServer: true,
        serverTotal: q.total,
      );
    }
    var shipping = 0.0;
    var tax = 0.0;
    for (final i in selected) {
      shipping += _shippingOf(i);
      tax += i.total * i.product.taxRate / 100;
    }
    final subtotal = selectedSubtotal;
    final discount = min(coupon?.value ?? 0.0, subtotal);
    return CartTotals(
      subtotal: subtotal,
      shipping: shipping,
      discount: discount,
      tax: double.parse(tax.toStringAsFixed(2)),
      shipments: g.length,
      freeShippingApplied: false,
    );
  }

  /// Asks the server for the exact price of the selected lines.
  Future<CartQuote?> refreshQuote() async {
    final lines = selected;
    if (lines.isEmpty) {
      quote = null;
      notifyListeners();
      return null;
    }
    quoting = true;
    quoteError = null;
    notifyListeners();
    try {
      final q = await _repo.quote(lines, couponCode: coupon?.code);
      if (q.couponError != null && coupon != null) coupon = null;
      quote = q;
    } on ApiException catch (e) {
      quoteError = e.message;
      quote = null;
    }
    quoting = false;
    notifyListeners();
    return quote;
  }

  // ─── Coupons ────────────────────────────────────────────────────────────
  Future<Coupon> applyCoupon(String code) async {
    final c = await _repo.validateCoupon(code, selected);
    coupon = c;
    quote = null;
    notifyListeners();
    return c;
  }

  void removeCoupon() {
    coupon = null;
    quote = null;
    notifyListeners();
  }

  /// The discount was priced for the old selection; drop it so it is
  /// applied again (the server re-checks it at checkout anyway).
  void _couponChanged() {
    if (coupon != null && selected.isEmpty) coupon = null;
  }

  /// Removes purchased items after a successful order.
  void removePurchased(List<CartItem> purchased) {
    items.removeWhere(purchased.contains);
    coupon = null;
    _save();
  }
}
