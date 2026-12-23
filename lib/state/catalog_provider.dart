import 'dart:math' as math;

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
  }) => ProductFilter(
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
  final List<int>? ids; // exactly these, in this order
  const ProductQuery({
    required this.title,
    this.text,
    this.categoryId,
    this.brandId,
    this.vendorId,
    this.flashSaleId,
    this.ids,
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
    _shelves.clear();
    _facets.clear();
    _missing.clear();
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

  DateTime? _flashAt;

  /// Fetches the flash sales again, so one the store adds shows up without
  /// restarting the app. At most every 20 seconds unless [force].
  Future<void> refreshFlashSales({bool force = false}) async {
    if (data == null) return;
    final now = DateTime.now();
    if (!force &&
        _flashAt != null &&
        now.difference(_flashAt!) < const Duration(seconds: 20)) {
      return;
    }
    _flashAt = now;
    try {
      final fresh = await _repo.flashSales();
      // the products on the cards: a new sale's may not be loaded yet
      await ensure([for (final f in fresh) ...f.productIds.take(4)]);
      c.flashSales = fresh;
      notifyListeners();
    } on ApiException {
      // offline: keep what is shown
    }
  }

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

  // ─── Products (read from the server, a page at a time) ────────────────
  final Map<String, Future<List<Product>>> _shelves = {};
  final Map<String, Future<ProductFacets>> _facets = {};
  final Set<int> _missing = {}; // asked for, but the store no longer sells them

  List<Product> get trending => c.popular;
  List<Product> get newArrivals => c.latest;
  List<Product> byIds(Iterable<int> ids) =>
      ids.map(c.product).whereType<Product>().toList();
  FlashSale? get activeFlashSale =>
      c.flashSales.where((f) => f.active).firstOrNull;
  List<Product> flashProducts(FlashSale fs) => byIds(fs.productIds);

  Future<ProductPage> page(
    Map<String, dynamic> query, {
    int page = 1,
    int perPage = 10,
  }) async {
    final res = await _repo.products(query, page: page, perPage: perPage);
    data?.keep(res.items);
    return res;
  }

  /// True while some of [ids] still have to be fetched.
  bool pending(Iterable<int> ids) =>
      ids.any((id) => c.product(id) == null && !_missing.contains(id));

  /// Fetches whichever of [ids] the app doesn't hold yet.
  final Set<int> _asking = {};
  Future<void> ensure(Iterable<int> ids) async {
    final need = [
      for (final id in ids.toSet())
        if (c.product(id) == null &&
            !_missing.contains(id) &&
            !_asking.contains(id))
          id,
    ];
    if (need.isEmpty) return;
    _asking.addAll(need);
    try {
      for (var i = 0; i < need.length; i += 100) {
        final chunk = need.skip(i).take(100).toList();
        await page({'ids': chunk}, perPage: 100);
        _missing.addAll(chunk.where((id) => c.product(id) == null));
      }
    } on ApiException {
      return; // offline: try again the next time they are asked for
    } finally {
      _asking.removeAll(need);
    }
    notifyListeners();
  }

  /// A short row of products (best sellers, more from a store…), fetched once.
  Future<List<Product>> shelf(Map<String, dynamic> query, {int perPage = 10}) =>
      _cached(
        _shelves,
        '$query $perPage',
        () async => (await page(query, perPage: perPage)).items,
      );

  Future<List<Product>> related(int id) =>
      _cached(_shelves, 'related $id', () async {
        final list = await _repo.relatedProducts(id);
        data?.keep(list);
        return list;
      });

  Future<T> _cached<T>(
    Map<String, Future<T>> cache,
    String key,
    Future<T> Function() fetch,
  ) {
    final hit = cache[key];
    if (hit != null) return hit;
    final future = fetch();
    cache[key] = future;
    // a failed request is not remembered
    future.then(
      (_) {},
      onError: (_) {
        cache.remove(key);
      },
    );
    return future;
  }

  Future<Product?> find(String idOrSlug) async {
    final held = c.products
        .where((p) => p.slug == idOrSlug || '${p.id}' == idOrSlug)
        .firstOrNull;
    final p = held ?? await _repo.productDetail(idOrSlug);
    if (p != null) data?.keep([p]);
    return p;
  }

  /// The product fresh from the server (price, stock, reviews may have changed).
  Future<Product?> reload(Product p) async {
    final fresh = await _repo.productDetail(p.slug.isEmpty ? p.id : p.slug);
    if (fresh != null) {
      data?.keep([fresh]);
      _shelves.remove('related ${p.id}');
    }
    return fresh;
  }

  Future<ReviewPage> reviews(
    int productId, {
    int page = 1,
    int perPage = 10,
    int? rating,
  }) => _repo.reviews(productId, page: page, perPage: perPage, rating: rating);

  // ─── Search & filter ────────────────────────────────────────────────────
  Map<String, dynamic> _query(
    ProductQuery q, [
    ProductFilter f = const ProductFilter(),
  ]) {
    final brands = {?q.brandId, ...f.brandIds};
    final vendors = {?q.vendorId, ...f.vendorIds};
    return {
      'q': (q.text?.trim().isEmpty ?? true) ? null : q.text!.trim(),
      'category': f.subCategoryId ?? q.categoryId,
      'brand': brands.isEmpty ? null : brands,
      'vendor': vendors.isEmpty ? null : vendors,
      'flash_sale': q.flashSaleId,
      'ids': q.ids,
      'min_price': f.price?.start.floor(),
      'max_price': f.price?.end.ceil(),
      'min_rating': f.minRating > 0 ? f.minRating : null,
      'in_stock': f.inStockOnly ? 1 : null,
      'on_sale': f.onSaleOnly ? 1 : null,
      'free_shipping': f.freeShippingOnly ? 1 : null,
    }..removeWhere((_, v) => v == null);
  }

  static const _sorts = {
    SortOption.relevance:
        'latest', // the server puts the best matches first for a search
    SortOption.popular: 'popular',
    SortOption.newest: 'latest',
    SortOption.priceLow: 'price_asc',
    SortOption.priceHigh: 'price_desc',
    SortOption.rating: 'rating',
    SortOption.discount: 'discount',
  };

  /// One page of a listing: a category, store, search… with its filters and sort.
  Future<ProductPage> listing(
    ProductQuery q,
    ProductFilter f,
    SortOption sort, {
    int page = 1,
    int perPage = 10,
  }) async {
    // a hand-picked list keeps its own order until it is sorted or filtered
    final ids = q.ids;
    if (ids != null && sort == SortOption.relevance && f.activeCount == 0) {
      final chunk = ids.skip((page - 1) * perPage).take(perPage).toList();
      if (chunk.isNotEmpty) await ensure(chunk);
      if (pending(chunk)) throw ApiException('Could not load these products.');
      return ProductPage(
        items: byIds(chunk),
        page: page,
        lastPage: math.max(1, (ids.length / perPage).ceil()),
        total: ids.length,
      );
    }
    return this.page(
      {..._query(q, f), 'sort': _sorts[sort]},
      page: page,
      perPage: perPage,
    );
  }

  /// The price range, brands and stores found in a listing before filtering.
  Future<ProductFacets> facets(
    ProductQuery q,
  ) => _cached(_facets, '${_query(q)}', () async {
    // asked directly: its one bare product must not replace a full one in the cache
    final res = await _repo.products({
      ..._query(q),
      'facets': 1,
      'include': '',
    }, perPage: 1);
    return res.facets ?? const ProductFacets();
  });

  /// Names of categories and brands that match what is being typed.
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
    return out.take(10).toList();
  }
}
