import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';

enum SortOption {
  relevance('Best match'),
  popular('Most popular'),
  newest('Newest first'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  rating('Top rated'),
  discount('Biggest discount');

  final String label;
  const SortOption(this.label);
}

class ProductFilter {
  final Set<int> brandIds;
  final Set<int> vendorIds;
  final RangeValues? price;
  final double minRating;
  final bool inStockOnly;
  final bool onSaleOnly;
  final bool freeShippingOnly;
  final int? subCategoryId;

  const ProductFilter({
    this.brandIds = const {},
    this.vendorIds = const {},
    this.price,
    this.minRating = 0,
    this.inStockOnly = false,
    this.onSaleOnly = false,
    this.freeShippingOnly = false,
    this.subCategoryId,
  });

  int get activeCount =>
      brandIds.length +
      vendorIds.length +
      (price != null ? 1 : 0) +
      (minRating > 0 ? 1 : 0) +
      (inStockOnly ? 1 : 0) +
      (onSaleOnly ? 1 : 0) +
      (freeShippingOnly ? 1 : 0) +
      (subCategoryId != null ? 1 : 0);

  ProductFilter copyWith({
    Set<int>? brandIds,
    Set<int>? vendorIds,
    RangeValues? price,
    bool clearPrice = false,
    double? minRating,
    bool? inStockOnly,
    bool? onSaleOnly,
    bool? freeShippingOnly,
    int? subCategoryId,
    bool clearSub = false,
  }) =>
      ProductFilter(
        brandIds: brandIds ?? this.brandIds,
        vendorIds: vendorIds ?? this.vendorIds,
        price: clearPrice ? null : (price ?? this.price),
        minRating: minRating ?? this.minRating,
        inStockOnly: inStockOnly ?? this.inStockOnly,
        onSaleOnly: onSaleOnly ?? this.onSaleOnly,
        freeShippingOnly: freeShippingOnly ?? this.freeShippingOnly,
        subCategoryId: clearSub ? null : (subCategoryId ?? this.subCategoryId),
      );
}

/// What a product listing shows: a category, a brand, a store, a flash sale
/// or a search term, plus user-chosen filters.
class ProductQuery {
  final String title;
  final String? text;
  final int? categoryId;
  final int? brandId;
  final int? vendorId;
  final int? flashSaleId;
  final bool onlyNew;
  final bool onlyDeals;
  const ProductQuery({
    required this.title,
    this.text,
    this.categoryId,
    this.brandId,
    this.vendorId,
    this.flashSaleId,
    this.onlyNew = false,
    this.onlyDeals = false,
  });
}

class CatalogProvider extends ChangeNotifier {
  final ShopRepository _repo;
  CatalogProvider(this._repo);

  Catalog? data;
  bool loading = false;
  String? error;

  bool get ready => data != null;
  Catalog get c => data!;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      data = await _repo.loadCatalog();
    } on ApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Could not load the store. ($e)';
    }
    loading = false;
    notifyListeners();
  }

  StoreConfig get store => c.config;

  /// The full article (lists only carry the excerpt).
  Future<String> blogContent(BlogPost post) => _repo.blogContent(post);

  int topCategoryOf(int id) {
    var cur = c.category(id);
    for (var i = 0; i < 10 && cur?.parentId != null; i++) {
      final parent = c.category(cur!.parentId!);
      if (parent == null) break;
      cur = parent;
    }
    return cur?.id ?? id;
  }

  // ─── Curated lists ──────────────────────────────────────────────────────
  List<Product> get trending => [...c.products]..sort((a, b) => b.sold.compareTo(a.sold));
  List<Product> get newArrivals => [...c.products]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<Product> get topRated => [...c.products]..sort((a, b) => b.rating.compareTo(a.rating));
  List<Product> get deals => c.products.where((p) => p.hasDiscount).toList()..sort((a, b) => b.activeDiscount.compareTo(a.activeDiscount));
  List<Product> get recommended {
    final list = [...c.products];
    list.sort((a, b) => ((a.id * 7919) % 101).compareTo((b.id * 7919) % 101));
    return list;
  }

  FlashSale? get activeFlashSale => c.flashSales.where((f) => f.active).firstOrNull;

  List<Product> flashProducts(FlashSale fs) => fs.productIds.map(c.product).whereType<Product>().toList();

  List<Product> related(Product p) => c.products
      .where((x) => x.id != p.id && (x.subCategoryId == p.subCategoryId || x.categoryId == p.categoryId))
      .take(12)
      .toList();

  List<Product> byVendor(int vendorId) => c.products.where((p) => p.vendorId == vendorId).toList();

  List<Product> byIds(Iterable<int> ids) => ids.map(c.product).whereType<Product>().toList();

  // ─── Search & filter ────────────────────────────────────────────────────
  bool _matches(Product p, String q) {
    final t = q.toLowerCase();
    final brand = c.brand(p.brandId)?.name.toLowerCase() ?? '';
    final cat = c.category(p.subCategoryId)?.name.toLowerCase() ?? '';
    return p.name.toLowerCase().contains(t) ||
        brand.contains(t) ||
        cat.contains(t) ||
        p.tags.any((tag) => tag.toLowerCase().contains(t)) ||
        (c.vendor(p.vendorId)?.name.toLowerCase().contains(t) ?? false);
  }

  List<Product> base(ProductQuery q) {
    Iterable<Product> list = c.products;
    if (q.flashSaleId != null) {
      final fs = c.flashSales.firstWhere((f) => f.id == q.flashSaleId);
      list = flashProducts(fs);
    }
    if (q.categoryId != null) {
      list = list.where((p) => p.categoryId == q.categoryId || p.subCategoryId == q.categoryId);
    }
    if (q.brandId != null) list = list.where((p) => p.brandId == q.brandId);
    if (q.vendorId != null) list = list.where((p) => p.vendorId == q.vendorId);
    if (q.onlyNew) list = list.where((p) => p.isNew);
    if (q.onlyDeals) list = list.where((p) => p.hasDiscount);
    if (q.text != null && q.text!.trim().isNotEmpty) {
      final words = q.text!.trim().toLowerCase().split(RegExp(r'\s+'));
      list = list.where((p) => words.every((w) => _matches(p, w)));
    }
    return list.toList();
  }

  List<Product> apply(List<Product> list, ProductFilter f, SortOption sort) {
    var r = list.where((p) {
      if (f.subCategoryId != null && p.subCategoryId != f.subCategoryId) return false;
      if (f.brandIds.isNotEmpty && !f.brandIds.contains(p.brandId)) return false;
      if (f.vendorIds.isNotEmpty && !f.vendorIds.contains(p.vendorId)) return false;
      if (f.price != null && (p.salePrice < f.price!.start || p.salePrice > f.price!.end)) return false;
      if (p.rating < f.minRating) return false;
      if (f.inStockOnly && !p.inStock) return false;
      if (f.onSaleOnly && !p.hasDiscount) return false;
      if (f.freeShippingOnly && !p.freeShipping) return false;
      return true;
    }).toList();
    switch (sort) {
      case SortOption.relevance:
        break;
      case SortOption.popular:
        r.sort((a, b) => b.sold.compareTo(a.sold));
      case SortOption.newest:
        r.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case SortOption.priceLow:
        r.sort((a, b) => a.salePrice.compareTo(b.salePrice));
      case SortOption.priceHigh:
        r.sort((a, b) => b.salePrice.compareTo(a.salePrice));
      case SortOption.rating:
        r.sort((a, b) => b.rating.compareTo(a.rating));
      case SortOption.discount:
        r.sort((a, b) => b.activeDiscount.compareTo(a.activeDiscount));
    }
    return r;
  }

  /// Live suggestions while the user types in search.
  List<String> suggestions(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return [];
    final out = <String>{};
    for (final cat in c.categoryById.values) {
      if (cat.name.toLowerCase().contains(t)) out.add(cat.name);
    }
    for (final b in c.brands) {
      if (b.name.toLowerCase().contains(t)) out.add(b.name);
    }
    for (final p in c.products) {
      if (p.name.toLowerCase().contains(t)) out.add(p.name);
      if (out.length > 12) break;
    }
    return out.take(10).toList();
  }
}
