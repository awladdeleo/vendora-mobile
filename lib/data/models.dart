import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'json.dart';

// Models built from the Laravel API (/api/v1). Amounts are in the store's
// base currency; SettingsProvider.money() converts them for display.

// ─── Catalog ──────────────────────────────────────────────────────────────

class Category {
  final int id;
  final String name;
  final String slug;
  final IconData icon;
  final Color color;
  final int? parentId;
  String image;
  String banner;
  int productCount;
  final List<Category> children = [];

  Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.icon,
    required this.color,
    this.parentId,
    this.image = '',
    this.banner = '',
    this.productCount = 0,
  });

  /// One category from `GET /categories` (children are added by the catalog).
  factory Category.fromJson(Map<String, dynamic> j) {
    final parent = asInt(j['parent_id']);
    return Category(
      id: asInt(j['id']),
      name: asString(j['name']),
      slug: asString(j['slug']),
      icon: iconForName(asString(j['name'])),
      color: paletteColor(asInt(j['id'])),
      parentId: parent == 0 ? null : parent,
      image: asString(j['image']),
      banner: asString(j['banner']),
      productCount: asInt(j['products_count']),
    );
  }
}

class Brand {
  final int id;
  final String name;
  final String slug;
  final Color color;
  final String image;
  final String banner;
  int productCount;
  Brand({required this.id, required this.name, required this.color, this.slug = '', this.image = '', this.banner = '', this.productCount = 0});
  String get initials => name.split(' ').take(2).map((w) => w.isEmpty ? '' : w[0]).join().toUpperCase();

  factory Brand.fromJson(Map<String, dynamic> j) => Brand(
        id: asInt(j['id']),
        name: asString(j['name']),
        slug: asString(j['slug']),
        color: paletteColor(asInt(j['id']) + 3),
        image: asString(j['image']),
        banner: asString(j['banner']),
        productCount: asInt(j['products_count']),
      );
}

class Vendor {
  final int id;
  final String name;
  final String slug;
  final String tagline;
  final String description;
  final Color color;
  final String location;
  final DateTime joined;
  final bool verified;
  final int followers;
  final int responseRate;
  final String shipsIn;
  final String logo;
  String banner;
  double rating;
  int reviewCount;
  int productCount;

  Vendor({
    required this.id,
    required this.name,
    required this.slug,
    required this.tagline,
    required this.description,
    required this.color,
    required this.location,
    required this.joined,
    this.verified = true,
    this.followers = 0,
    this.responseRate = 0,
    this.shipsIn = '',
    this.logo = '',
    this.banner = '',
    this.rating = 0,
    this.reviewCount = 0,
    this.productCount = 0,
  });

  String get initials => name.trim().split(RegExp(r'[\s_]+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();

  factory Vendor.fromJson(Map<String, dynamic> j) {
    final rating = asMap(j['rating']);
    return Vendor(
      id: asInt(j['id']),
      name: asString(j['name']).replaceAll('_', ' '),
      slug: asString(j['slug']),
      tagline: asString(j['short_description']),
      description: plainText(asString(j['description'], asString(j['short_description']))),
      color: paletteColor(asInt(j['id']) + 5),
      location: asString(j['location']),
      joined: asDate(j['joined_at']) ?? DateTime.now(),
      logo: asString(j['logo']),
      banner: asString(j['banner']),
      rating: asDouble(rating['average']),
      reviewCount: asInt(rating['count']),
      productCount: asInt(j['products_count']),
    );
  }
}

class OptionValue {
  final int id;
  final String label;
  final Color? color;
  final double priceDelta;
  const OptionValue(this.label, {this.id = 0, this.color, this.priceDelta = 0});
}

class ProductOption {
  final int id;
  final String name;
  final List<OptionValue> values;
  const ProductOption(this.name, this.values, {this.id = 0});
}

/// One buyable combination of a variable product (e.g. Red / XL).
class ProductVariation {
  final int id;
  final String name;
  final Map<String, String> values; // option name -> value name
  final double price;
  final double regularPrice;
  final int stock;
  final String thumbnail;
  final bool isDefault;
  const ProductVariation({
    required this.id,
    required this.name,
    required this.values,
    required this.price,
    required this.regularPrice,
    required this.stock,
    this.thumbnail = '',
    this.isDefault = false,
  });

  factory ProductVariation.fromJson(Map<String, dynamic> j) => ProductVariation(
        id: asInt(j['id']),
        name: asString(j['name']),
        values: asMap(j['values']).map((k, v) => MapEntry(k, asString(v))),
        price: asDouble(j['price']),
        regularPrice: asDouble(j['regular_price']),
        stock: stockOf(j),
        thumbnail: asString(j['thumbnail']),
        isDefault: j['is_default'] == true,
      );
}

class WholesaleTier {
  final int minQty;
  final double discountPercent;
  const WholesaleTier(this.minQty, this.discountPercent);
}

class FlashDeal {
  final int flashSaleId;
  final double discountPercent;
  final DateTime endsAt;
  final int totalStock; // 0 = not tracked
  final int sold;
  const FlashDeal({
    required this.flashSaleId,
    required this.discountPercent,
    required this.endsAt,
    this.totalStock = 0,
    this.sold = 0,
  });
  bool get active => endsAt.isAfter(DateTime.now());
}

class Product {
  final int id;
  final String slug;
  final String name;
  final String description;
  final int categoryId; // top level
  final int subCategoryId;
  final int? brandId;
  final int vendorId;
  final String vendorName;
  final double price; // regular price
  final double currentPrice; // what the shopper pays now (flash / discount applied)
  final double discountPercent;
  final int stock;
  /// The admin's "Show stock quantity": when off, only "In stock" is shown.
  final bool showStock;
  final List<String> tags;
  final List<String> images;
  final String thumbnail;
  final String sku;
  final Map<String, String> specs;
  final String warranty;
  final String shippingInfo;
  final String returnPolicy;
  final int minOrderQty;
  final int? maxOrderQty;
  final List<ProductOption> options;
  final List<ProductVariation> variations;
  final List<WholesaleTier> wholesale;
  final int sold;
  final DateTime createdAt;
  final bool freeShipping;
  final double shippingCharge;
  final bool shippingPerItem;
  final double taxRate;
  final bool cashOnDelivery;
  final List<Review> reviews;
  int reviewCount;
  FlashDeal? flash;
  double rating;

  Product({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryId,
    required this.subCategoryId,
    required this.brandId,
    required this.vendorId,
    required this.price,
    required this.discountPercent,
    required this.stock,
    required this.tags,
    required this.images,
    required this.thumbnail,
    required this.sku,
    required this.specs,
    required this.warranty,
    required this.shippingInfo,
    required this.returnPolicy,
    required this.minOrderQty,
    required this.options,
    required this.wholesale,
    required this.sold,
    required this.createdAt,
    required this.freeShipping,
    required this.reviews,
    required this.rating,
    this.slug = '',
    this.showStock = false,
    this.vendorName = '',
    double? currentPrice,
    this.maxOrderQty,
    this.variations = const [],
    this.shippingCharge = 0,
    this.shippingPerItem = false,
    this.taxRate = 0,
    this.cashOnDelivery = true,
    this.reviewCount = 0,
    this.flash,
  }) : currentPrice = currentPrice ?? price;

  /// A product from `GET /products?include=details,reviews`.
  /// [topCategoryOf] maps a category id to its top-level parent.
  factory Product.fromJson(Map<String, dynamic> j, {required int Function(int) topCategoryOf, int refundDays = 0}) {
    final category = asMap(j['category']);
    final subId = asInt(category['id']);
    final shipping = asMap(j['shipping']);
    final flash = asMap(j['flash']);
    final discount = asDouble(j['discount_percent']);
    final thumbnail = asString(j['thumbnail']);
    final images = asList(j['images']).map((e) => asString(e)).where((e) => e.isNotEmpty).toList();
    final shipDays = asInt(shipping['time']);
    final free = shipping['free'] == true;

    final options = asList(j['attributes']).map((a) {
      final attr = asMap(a);
      final isColor = asString(attr['selector']).toLowerCase().contains('color');
      return ProductOption(
        asString(attr['name']),
        asList(attr['values']).map((v) {
          final value = asMap(v);
          return OptionValue(asString(value['name']), id: asInt(value['id']), color: isColor ? hexColor(asString(value['color'])) : null);
        }).toList(),
        id: asInt(attr['id']),
      );
    }).toList();

    return Product(
      id: asInt(j['id']),
      slug: asString(j['slug']),
      name: asString(j['name']),
      description: plainText(asString(j['description'], asString(j['short_description']))),
      categoryId: subId == 0 ? 0 : topCategoryOf(subId),
      subCategoryId: subId,
      brandId: asMap(j['brand'])['id'] == null ? null : asInt(asMap(j['brand'])['id']),
      vendorId: asInt(asMap(j['vendor'])['id']),
      vendorName: asString(asMap(j['vendor'])['name']),
      price: asDouble(j['regular_price']),
      currentPrice: asDouble(j['price']),
      discountPercent: discount,
      showStock: j['show_stock'] == true,
      stock: stockOf(j),
      tags: const [],
      images: images.isEmpty ? [thumbnail] : images,
      thumbnail: thumbnail,
      sku: asString(j['sku']),
      specs: parseSpecs(asString(j['specification'])),
      warranty: '',
      shippingInfo: [
        free ? 'Free delivery' : 'Delivery charge applies',
        if (shipDays > 0) 'ships in $shipDays day${shipDays == 1 ? '' : 's'}',
      ].join(' · '),
      returnPolicy: j['refundable'] == true
          ? (refundDays > 0 ? 'Returns accepted within $refundDays days of delivery' : 'Returns accepted')
          : 'This item cannot be returned',
      minOrderQty: asInt(j['min_order'], 1),
      maxOrderQty: j['max_order'] == null ? null : asInt(j['max_order']),
      options: options,
      variations: asList(j['variations']).map((v) => ProductVariation.fromJson(asMap(v))).toList(),
      wholesale: const [],
      sold: asInt(j['sold']),
      createdAt: asDate(j['created_at']) ?? DateTime.now(),
      freeShipping: free,
      shippingCharge: asDouble(shipping['charge']),
      shippingPerItem: shipping['per_item'] == true,
      taxRate: asDouble(j['tax_rate']),
      cashOnDelivery: j['cash_on_delivery'] != false,
      reviews: asList(j['reviews']).map((r) => Review.fromJson(asMap(r))).toList(),
      reviewCount: asInt(j['reviews_count']),
      rating: asDouble(j['rating']),
      flash: flash.isEmpty
          ? null
          : FlashDeal(
              flashSaleId: asInt(flash['flash_sale_id']),
              discountPercent: discount,
              endsAt: asDate(flash['ends_at']) ?? DateTime.now(),
            ),
    );
  }

  bool get isVariable => variations.isNotEmpty;
  bool get inStock => isVariable ? variations.any((v) => v.stock > 0) : stock > 0;
  bool get lowStock => stock > 0 && stock <= 10;

  /// "Always Stock In" products have no count (see stockOf).
  static const unlimited = 9999;

  /// What the shop shows about stock, like the website: the count only when
  /// the admin allows it and the product has one.
  String stockLabel([int? count]) {
    final n = count ?? stock;
    if (n <= 0) return 'Out of stock';
    if (!showStock || n >= unlimited) return 'In stock';
    return n <= 10 ? 'Only $n left' : 'In stock ($n available)';
  }

  /// The count may be shown: the admin allows it and there is one.
  bool countShown([int? count]) => showStock && (count ?? stock) > 0 && (count ?? stock) < unlimited;
  bool get isNew => DateTime.now().difference(createdAt).inDays <= 30;
  bool get onFlashSale => flash != null && flash!.active;

  /// Discount shown on the card (flash sale or the product's own discount).
  double get activeDiscount => discountPercent;
  bool get hasDiscount => activeDiscount > 0;

  /// The variation the chosen options make, if this is a variable product.
  ProductVariation? variationFor(Map<String, String> options) {
    if (!isVariable) return null;
    for (final v in variations) {
      if (v.values.entries.every((e) => options[e.key] == e.value)) return v;
    }
    return null;
  }

  /// Stock for the chosen options (the variation's own stock).
  int stockFor(Map<String, String> options) => variationFor(options)?.stock ?? (isVariable ? 0 : stock);

  /// Unit price for the chosen options, as the server prices it.
  double unitPrice({Map<String, String> options = const {}, int qty = 1}) =>
      variationFor(options)?.price ?? (isVariable && options.isNotEmpty ? defaultVariation?.price ?? currentPrice : currentPrice);

  double get salePrice => unitPrice(options: defaultOptions);

  double originalPrice({Map<String, String> options = const {}}) => variationFor(options)?.regularPrice ?? price;

  ProductVariation? get defaultVariation =>
      variations.where((v) => v.isDefault).firstOrNull ?? variations.firstOrNull;

  Map<String, String> get defaultOptions {
    final v = defaultVariation;
    if (v != null) return Map.of(v.values);
    return {for (final o in options) if (o.values.isNotEmpty) o.name: o.values.first.label};
  }
}

class Review {
  final int id;
  final String userName;
  final double rating;
  final String comment;
  final DateTime date;
  final List<String> images;
  final String? vendorReply;
  final bool verifiedPurchase;
  const Review({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.date,
    this.images = const [],
    this.vendorReply,
    this.verifiedPurchase = true,
  });

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: asInt(j['id']),
        userName: asString(j['author'], 'Customer'),
        rating: asDouble(j['rating']),
        comment: asString(j['comment']),
        date: asDate(j['created_at']) ?? DateTime.now(),
        images: asList(j['images']).map((e) => asString(e)).toList(),
        vendorReply: j['seller_reply'] == null || asString(j['seller_reply']).isEmpty ? null : asString(j['seller_reply']),
        verifiedPurchase: j['verified_purchase'] == true,
      );
}

class FlashSale {
  final int id;
  final String title;
  final String slug;
  final String subtitle;
  final String banner;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<int> productIds;
  final Gradient gradient;
  const FlashSale({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.startsAt,
    required this.endsAt,
    required this.productIds,
    required this.gradient,
    this.slug = '',
    this.banner = '',
  });
  bool get active => DateTime.now().isAfter(startsAt) && DateTime.now().isBefore(endsAt);
  bool get upcoming => DateTime.now().isBefore(startsAt);

  factory FlashSale.fromJson(Map<String, dynamic> j, Gradient gradient) {
    final ids = asList(j['product_ids']).map((e) => asInt(e)).toList();
    return FlashSale(
      id: asInt(j['id']),
      title: asString(j['title']),
      slug: asString(j['slug']),
      subtitle: ids.isEmpty ? 'Limited time deals' : '${ids.length} deals · limited time',
      banner: asString(j['banner']),
      startsAt: asDate(j['starts_at']) ?? DateTime.now(),
      endsAt: asDate(j['ends_at']) ?? DateTime.now(),
      productIds: ids,
      gradient: gradient,
    );
  }
}

enum BannerAction { category, flashSale, vendor, search, brand, product, shop }

class PromoBanner {
  final String title;
  final String subtitle;
  final String cta;
  final String image;
  final Gradient gradient;
  final BannerAction action;
  final String value;
  final double? aspectRatio; // width / height of the image

  const PromoBanner({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.image,
    required this.gradient,
    required this.action,
    required this.value,
    this.aspectRatio,
  });

  /// A slide or ad from `GET /home`; its website link decides where a tap goes.
  factory PromoBanner.fromJson(Map<String, dynamic> j, Gradient gradient) {
    final (action, value) = linkAction(asString(j['link']));
    final ratio = asDouble(j['aspect_ratio']);
    return PromoBanner(
      title: asString(j['title']),
      subtitle: asString(j['subtitle']),
      cta: asString(j['button_text'], 'Shop now'),
      image: asString(j['image']),
      gradient: gradient,
      action: action,
      value: value,
      aspectRatio: ratio > 0 ? ratio : null,
    );
  }

  /// A website link (`/product/x`, `/shop?category=y`, `/brand/z`…) as an app action.
  static (BannerAction, String) linkAction(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null || link.trim().isEmpty) return (BannerAction.search, '');
    final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final q = uri.queryParameters;
    String at(int i) => seg.length > i ? Uri.decodeComponent(seg[i]) : '';
    switch (at(0)) {
      case 'product':
        if (at(1).isNotEmpty) return (BannerAction.product, at(1));
      case 'brand':
        if (at(1).isNotEmpty) return (BannerAction.brand, at(1));
      case 'store':
        if (at(1).isNotEmpty) return (BannerAction.vendor, at(1));
      case 'flash-sales':
      case 'flash-sale':
        return (BannerAction.flashSale, at(1));
      case 'shop':
        final cat = q['category'] ?? q['categories'] ?? '';
        if (cat.isNotEmpty) return (BannerAction.category, cat);
        final text = q['search'] ?? q['q'] ?? q['keyword'] ?? '';
        if (text.isNotEmpty) return (BannerAction.search, text);
        return (BannerAction.shop, '');
    }
    return (BannerAction.search, '');
  }
}

/// The website's main slider (Settings > main slider): the shape of its images and
/// the two ads beside it ("Half Body With 2 Ads").
class HomeSlider {
  final String type;
  final double aspectRatio; // width / height of the slide images
  final List<PromoBanner> slides;
  final List<PromoBanner> ads;
  const HomeSlider({required this.type, required this.aspectRatio, required this.slides, this.ads = const []});
}

class BlogPost {
  final int id;
  final String slug;
  final String title;
  final String category;
  final String image;
  final String excerpt;
  String content; // HTML, loaded when the post is opened
  final String author;
  final DateTime date;
  final int readMinutes;
  BlogPost({
    required this.id,
    required this.title,
    required this.category,
    required this.image,
    required this.excerpt,
    required this.content,
    required this.author,
    required this.date,
    required this.readMinutes,
    this.slug = '',
  });

  factory BlogPost.fromJson(Map<String, dynamic> j) => BlogPost(
        id: asInt(j['id']),
        slug: asString(j['slug']),
        title: asString(j['title']),
        category: asString(asMap(j['category'])['name'], 'Blog'),
        image: asString(j['thumbnail'], asString(j['banner'])),
        excerpt: plainText(asString(j['excerpt'])),
        content: asString(j['content']),
        author: asString(j['author'], 'Editorial team'),
        date: asDate(j['published_at']) ?? DateTime.now(),
        readMinutes: asInt(j['read_minutes'], 1),
      );
}

// ─── Commerce ─────────────────────────────────────────────────────────────

enum CouponType { percent, fixed, freeShipping }

/// A coupon the server accepted for the current cart. [value] is the discount
/// it gives on that cart (type fixed).
class Coupon {
  final String code;
  final String title;
  final CouponType type;
  final double value;
  final double minSpend;
  final double? maxDiscount;
  final DateTime expiresAt;
  final int? vendorId;
  const Coupon({
    required this.code,
    required this.title,
    required this.type,
    required this.value,
    required this.minSpend,
    required this.expiresAt,
    this.maxDiscount,
    this.vendorId,
  });
}

class CartItem {
  final Product product;
  int qty;
  final Map<String, String> options;
  bool selected;
  CartItem({required this.product, required this.qty, required this.options, this.selected = true});

  String get key => '${product.id}|${(options.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).map((e) => '${e.key}:${e.value}').join(',')}';
  ProductVariation? get variation => product.variationFor(options);
  double get unitPrice => product.unitPrice(options: options, qty: qty);
  double get total => unitPrice * qty;
  String get optionsLabel => options.values.join(' · ');
  int get stock => product.stockFor(options);

  /// What the API needs for this line.
  Map<String, dynamic> toLine() => {
        'product_id': product.id,
        if (variation != null) 'variation_id': variation!.id,
        'quantity': qty,
      };

  Map<String, dynamic> toJson() => {'id': product.id, 'qty': qty, 'options': options, 'selected': selected};
}

/// The server's price for the selected cart lines (`POST /cart/quote`).
/// One store's part of the cart: its items and what it charges to deliver them.
typedef StoreTotals = ({double subtotal, double shipping});

class CartQuote {
  final double subtotal;
  final double discount;
  final double tax;
  final double shipping;
  final double total;
  final List<String> problems; // lines the server could not sell
  final List<PaymentMethod> paymentMethods;
  final String? couponError;
  final Map<int, StoreTotals> stores; // by vendor id; empty in single-vendor mode
  const CartQuote({
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.shipping,
    required this.total,
    this.problems = const [],
    this.paymentMethods = const [],
    this.couponError,
    this.stores = const {},
  });

  factory CartQuote.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['totals']);
    const reasons = {
      'out_of_stock': 'is out of stock',
      'unavailable': 'is no longer available',
      'variation_required': 'needs a size / colour',
    };
    final stores = <int, StoreTotals>{};
    for (final line in asList(j['items']).map(asMap)) {
      if (line['vendor'] == null) continue;
      final id = asInt(asMap(line['vendor'])['id']);
      final sum = stores[id] ?? (subtotal: 0.0, shipping: 0.0);
      stores[id] = (subtotal: sum.subtotal + asDouble(line['subtotal']), shipping: sum.shipping + asDouble(line['shipping']));
    }
    return CartQuote(
      stores: stores,
      subtotal: asDouble(t['subtotal']),
      discount: asDouble(t['discount']),
      tax: asDouble(t['tax']),
      shipping: asDouble(t['shipping']),
      total: asDouble(t['total']),
      problems: asList(j['removed']).map((r) {
        final m = asMap(r);
        return '${asString(m['name'], 'An item')} ${reasons[m['reason']] ?? 'cannot be ordered'}';
      }).toList(),
      paymentMethods: asList(j['payment_methods']).map((p) => PaymentMethod.fromJson(asMap(p))).toList(),
      couponError: j['coupon_error'] == null ? null : asString(j['coupon_error']),
    );
  }
}

class Address {
  final String id;
  final String label;
  final String name;
  final String phone;
  final String line1;
  final String area;
  final String city;
  final String zip;
  final String country;
  final bool isDefault;
  const Address({
    required this.id,
    required this.label,
    required this.name,
    required this.phone,
    required this.line1,
    required this.area,
    required this.city,
    required this.zip,
    required this.country,
    this.isDefault = false,
  });

  String get full => [line1, area, '$city $zip'.trim(), country].where((s) => s.isNotEmpty).join(', ');

  /// Name and phone, whichever there are: the server keeps no name with an address.
  String get contact => [name, phone].where((s) => s.trim().isNotEmpty).join(' · ');

  /// The single address line the server keeps.
  String get addressLine => [line1, area, city].where((s) => s.trim().isNotEmpty).join(', ');

  Address copyWith({bool? isDefault}) => Address(
        id: id,
        label: label,
        name: name,
        phone: phone,
        line1: line1,
        area: area,
        city: city,
        zip: zip,
        country: country,
        isDefault: isDefault ?? this.isDefault,
      );

  Map<String, dynamic> toApi() => {
        'title': label,
        'address': addressLine,
        'country': country,
        'postal_code': zip,
        'phone': phone,
        'is_default': isDefault,
      };

  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: asString(j['id']),
        label: asString(j['title'], 'Address'),
        name: '',
        phone: asString(j['phone']),
        line1: asString(j['address']),
        area: '',
        city: '',
        zip: asString(j['postal_code']),
        country: asString(j['country']),
        isDefault: j['is_default'] == true,
      );
}

/// Delivery is charged per product by the store; there is one delivery method.
class ShippingMethod {
  final String id;
  final String name;
  final String eta;
  final double fee;
  final IconData icon;
  const ShippingMethod(this.id, this.name, this.eta, this.fee, this.icon);

  static const all = [
    ShippingMethod('standard', 'Standard Delivery', 'Delivery charge depends on the items', 0, Icons.local_shipping_outlined),
  ];
}

class PaymentMethod {
  final String id; // the backend code, e.g. "cash on delivery", "bkash"
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final String logo;
  final bool online;
  const PaymentMethod(this.id, this.name, this.description, this.icon, this.color, {this.logo = '', this.online = true});

  static const cashOnDelivery = 'cash on delivery';
  bool get isCod => id == cashOnDelivery;

  /// Filled from `GET /config` (payment_methods switched on in admin).
  static List<PaymentMethod> all = const [
    PaymentMethod(cashOnDelivery, 'Cash On Delivery', 'Pay when you receive the order', Icons.payments_outlined, Color(0xFF12B76A), online: false),
  ];

  factory PaymentMethod.fromJson(Map<String, dynamic> j) {
    final code = asString(j['code']);
    final online = j['online'] != false;
    const looks = <String, (IconData, Color)>{
      cashOnDelivery: (Icons.payments_outlined, Color(0xFF12B76A)),
      'bkash': (Icons.account_balance_wallet_outlined, Color(0xFFE2136E)),
      'nagad': (Icons.account_balance_wallet_outlined, Color(0xFFF7941D)),
      'paypal': (Icons.paypal_outlined, Color(0xFF003087)),
      'stripe': (Icons.credit_card, Color(0xFF635BFF)),
      'sslcommerz': (Icons.credit_card, Color(0xFF2E90FA)),
      'rozarpay': (Icons.credit_card, Color(0xFF0C2451)),
    };
    final look = looks[code] ?? (Icons.credit_card, const Color(0xFF2E90FA));
    return PaymentMethod(
      code,
      asString(j['name'], code),
      online ? 'Pay securely on the payment page' : 'Pay when you receive the order',
      look.$1,
      look.$2,
      logo: asString(j['logo']),
      online: online,
    );
  }

  @override
  bool operator ==(Object other) => other is PaymentMethod && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// Mirrors `Order::ORDER_STATUS_*` constants on the backend.
enum OrderStatus {
  pending('Pending', Icons.schedule, Color(0xFFF79009)),
  confirmed('Confirm', Icons.task_alt, Color(0xFF2E90FA)),
  readyToShip('Ready To Ship', Icons.inventory_2_outlined, Color(0xFF7A5AF8)),
  shipped('Shipped', Icons.local_shipping_outlined, Color(0xFF0BA5EC)),
  delivered('Delivered', Icons.check_circle_outline, Color(0xFF12B76A)),
  cancelled('Cancelled', Icons.cancel_outlined, Color(0xFFF04438)),
  returned('Returned', Icons.assignment_return_outlined, Color(0xFF667085));

  final String label;
  final IconData icon;
  final Color color;
  const OrderStatus(this.label, this.icon, this.color);

  static const flow = [pending, confirmed, readyToShip, shipped, delivered];
  bool get isTerminal => this == cancelled || this == returned;

  static OrderStatus fromLabel(String s) {
    if (s == 'Cancel Shipment') return confirmed;
    return OrderStatus.values.firstWhere((e) => e.label.toLowerCase() == s.toLowerCase(), orElse: () => pending);
  }
}

class OrderItem {
  final String key;
  final int productId;
  final String name;
  final String image;
  final double price;
  final int qty;
  final Map<String, String> options;
  final int vendorId;
  final String status;

  /// Why the seller or the store took it out of the order.
  final String cancelReason;
  bool reviewed;
  bool refundRequested;

  /// Where its return stands; null when none was asked for.
  final RefundStatus? refundStatus;
  final String refundId; // its return request, to open it
  final bool canReviewItem;
  final bool canRefundItem;
  OrderItem({
    required this.productId,
    required this.name,
    required this.image,
    required this.price,
    required this.qty,
    required this.options,
    required this.vendorId,
    this.key = '',
    this.status = '',
    this.cancelReason = '',
    this.reviewed = false,
    this.refundRequested = false,
    this.refundStatus,
    this.refundId = '',
    this.canReviewItem = false,
    this.canRefundItem = false,
  });
  double get total => price * qty;

  /// Taken out of the order: not delivered, not paid for, no review or return.
  bool get cancelled => status.toLowerCase() == 'cancelled';

  factory OrderItem.fromJson(Map<String, dynamic> j) {
    final live = asString(j['status']).toLowerCase() != 'cancelled';
    final variation = asString(j['variation_name']);
    return OrderItem(
      key: asString(j['key']),
      productId: asInt(j['product_id']),
      name: asString(j['name']),
      image: asString(j['thumbnail']),
      price: asDouble(j['price']),
      qty: asInt(j['quantity'], 1),
      options: variation.isEmpty ? const {} : {'Variant': variation},
      vendorId: asInt(j['vendor_id']),
      status: asString(j['status']),
      cancelReason: asString(j['cancel_reason']),
      reviewed: j['reviewed'] == true,
      refundRequested: j['refund'] != null,
      refundStatus: j['refund'] is Map ? RefundStatus.fromLabel(asString((j['refund'] as Map)['status'])) : null,
      refundId: j['refund'] is Map ? asString((j['refund'] as Map)['id']) : '',
      canReviewItem: live && j['can_review'] == true,
      canRefundItem: live && j['can_refund'] == true,
    );
  }
}

/// What the customer thinks of the seller: the website's three faces.
enum SellerMood {
  negative('Negative'),
  neutral('Neutral'),
  positive('Positive');

  const SellerMood(this.label);
  final String label;
}

/// A review being written for a delivered item: the product, its seller and
/// the delivery, as on the website.
class ReviewDraft {
  /// The words for 1 to 5 stars.
  static const words = ['Very Poor', 'Poor', 'Neutral', 'Satisfactory', 'Delightful'];
  static const maxPhotos = 5;

  final int productRating;
  final String productText;
  final List<Uint8List> photos;

  /// Null when the shop has one seller only: there is no seller to rate.
  final SellerMood? seller;
  final String sellerText;
  final int deliveryRating;
  final String deliveryText;
  final bool anonymous;
  const ReviewDraft({
    this.productRating = 5,
    this.productText = '',
    this.photos = const [],
    this.seller,
    this.sellerText = '',
    this.deliveryRating = 5,
    this.deliveryText = '',
    this.anonymous = false,
  });

  Map<String, String> toApi() => {
        'product_rating': '$productRating',
        'product_review_type': words[productRating - 1],
        if (productText.trim().isNotEmpty) 'product_review': productText.trim(),
        if (seller != null) 'seller_review_type': seller!.label,
        if (seller != null && sellerText.trim().isNotEmpty) 'seller_review': sellerText.trim(),
        'delivery_rating': '$deliveryRating',
        'delivery_review_type': words[deliveryRating - 1],
        if (deliveryText.trim().isNotEmpty) 'delivery_review': deliveryText.trim(),
        'anonymous': anonymous ? '1' : '0',
      };
}

class OrderHistory {
  final OrderStatus status;
  final DateTime date;
  final String note;
  const OrderHistory(this.status, this.date, this.note);
}

/// The step an order-history entry belongs to; null when it is not a step
/// (payments, refunds). The server files several steps under "Processing",
/// so those are told apart by their text.
OrderStatus? historyStatus(String action, String description) {
  final a = action.toLowerCase();
  final d = description.toLowerCase();
  if (a.contains('payment') || a.contains('refund')) return null;
  if (a.contains('cancel')) return d.contains('returned') ? OrderStatus.returned : OrderStatus.cancelled;
  if (a.contains('return')) return OrderStatus.returned;
  if (a.contains('deliver')) return OrderStatus.delivered;
  if (a.contains('shipped')) return OrderStatus.shipped;
  if (d.contains('shipment cancelled')) return null;
  if (a.contains('ready') || d.contains('ready to ship')) return OrderStatus.readyToShip;
  if (a.contains('confirm') || d.contains('has been confirmed')) return OrderStatus.confirmed;
  return d.contains('pending') || a.contains('placed') ? OrderStatus.pending : null;
}

/// Who brings an order and how far it is (the website's delivery card).
/// A server without this leaves everything but the tracking empty.
class Delivery {
  final String number;
  final String status;
  final String trackingId;
  final String trackingLink;
  final String partner; // a courier, or "<store> delivery"
  final String partnerPhone;
  final String partnerLogo; // a courier's logo; empty for the store's own delivery
  final bool inHouse; // delivered by the store's own people
  final String person; // the store's own delivery person
  final String personPhone; // only while the parcel is on the road
  final DateTime? expected;
  final DateTime? delivered;
  final List<({String status, DateTime date})> updates; // newest first
  const Delivery({
    this.number = '',
    this.status = '',
    this.trackingId = '',
    this.trackingLink = '',
    this.partner = '',
    this.partnerPhone = '',
    this.partnerLogo = '',
    this.inHouse = false,
    this.person = '',
    this.personPhone = '',
    this.expected,
    this.delivered,
    this.updates = const [],
  });

  bool get stopped => status == 'Returned' || status == 'Cancelled';

  static String label(String status) => switch (status) {
        'Pending' => 'Packed',
        'Confirm' => 'Confirmed for delivery',
        'Picked' => 'Picked up',
        'Shipped' => 'On the way',
        _ => status,
      };

  factory Delivery.fromJson(Map<String, dynamic> j) {
    final partner = asMap(j['partner']);
    final person = asMap(j['delivery_person']);
    return Delivery(
      number: asString(j['number']),
      status: asString(j['status']),
      trackingId: asString(j['tracking_id']),
      trackingLink: asString(j['tracking_link']),
      partner: asString(partner['name'], asString(j['courier'])),
      partnerPhone: asString(partner['phone']),
      partnerLogo: asString(partner['logo']),
      inHouse: partner['in_house'] == true,
      person: asString(person['name']),
      personPhone: asString(person['phone']),
      expected: asDate(j['estimated_at']),
      delivered: asDate(j['delivered_at']),
      updates: [
        for (final u in asList(j['updates']).map(asMap))
          if (asDate(u['date']) case final at?) (status: asString(u['status']), date: at),
      ],
    );
  }
}

/// One step of an order's progress. [date] is null when the server has none.
typedef OrderStep = ({OrderStatus status, DateTime? date, bool reached, bool current});

class Order {
  final String code;
  final String batch;
  final DateTime date;
  OrderStatus status;
  final List<OrderItem> items;
  final Address address;
  final PaymentMethod payment;
  bool paid;
  final ShippingMethod shippingMethod;
  final double subtotal;
  final double shipping;
  final double discount;
  final double tax;
  final double grandTotal;

  /// What cancelled items took off the bill; [grandTotal] is already without it.
  final double cancelledTotal;
  final String? couponCode;
  final String note;
  final String? trackingNumber;
  Delivery? delivery; // null until it is handed over, and in the orders list
  List<OrderHistory> history;
  final bool cancellable;
  final String vendorName;
  final int vendorId;
  String? paymentUrl; // online payment page, right after checkout

  Order({
    required this.code,
    required this.date,
    required this.status,
    required this.items,
    required this.address,
    required this.payment,
    required this.paid,
    required this.shippingMethod,
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.tax,
    required this.history,
    this.batch = '',
    double? grandTotal,
    this.cancelledTotal = 0,
    this.couponCode,
    this.note = '',
    this.trackingNumber,
    this.delivery,
    this.cancellable = false,
    this.vendorName = '',
    this.vendorId = 0,
    this.paymentUrl,
  }) : grandTotal = grandTotal ?? subtotal + shipping + tax - discount;

  double get total => grandTotal;

  /// The steps up to [status] count as reached even when the history has no
  /// entry for them: the status is what the store goes by.
  List<OrderStep> get steps {
    DateTime? when(OrderStatus s) =>
        s == OrderStatus.pending ? date : history.where((h) => h.status == s).lastOrNull?.date;
    final at = OrderStatus.flow.indexOf(status);
    return [
      for (final (i, s) in OrderStatus.flow.indexed)
        if (!status.isTerminal)
          (status: s, date: i <= at ? when(s) : null, reached: i <= at, current: i == at)
        else if (when(s) != null)
          (status: s, date: when(s), reached: true, current: false),
      if (status.isTerminal) (status: status, date: when(status), reached: true, current: true),
    ];
  }

  /// Without cancelled items, unless the whole order was cancelled.
  int get itemCount {
    final live = items.where((i) => !i.cancelled);
    return (live.isEmpty ? items : live).fold(0, (s, i) => s + i.qty);
  }

  bool get canCancel => cancellable;
  bool get canRefund => status == OrderStatus.delivered && items.any((i) => i.canRefundItem);
  bool get canReview => status == OrderStatus.delivered && items.any((i) => i.canReviewItem);

  factory Order.fromJson(Map<String, dynamic> j) {
    final totals = asMap(j['totals']);
    final status = OrderStatus.fromLabel(asString(j['status']));
    // an older server sends the total with the cancelled items still in it
    final cancelledItems = totals.containsKey('cancelled') || status == OrderStatus.cancelled
        ? 0.0
        : asList(j['items'])
              .map(asMap)
              .where((i) => asString(i['status']).toLowerCase() == 'cancelled')
              .fold(0.0, (s, i) => s + asDouble(i['total']));
    final shipment = asMap(j['shipment']);
    final methodCode = asString(j['payment_method']);
    final known = PaymentMethod.all.where((m) => m.id == methodCode).firstOrNull;
    final history = <OrderHistory>[];
    for (final m in asList(j['history']).map(asMap)) {
      final note = plainText(asString(m['description']));
      final step = historyStatus(asString(m['action']), note);
      final at = asDate(m['date']);
      if (step != null && at != null) history.add(OrderHistory(step, at, note));
    }
    // the orders list carries no history, only this date
    final deliveredAt = asDate(j['delivered_at']);
    if (deliveredAt != null && !history.any((h) => h.status == OrderStatus.delivered)) {
      history.add(OrderHistory(OrderStatus.delivered, deliveredAt, ''));
    }
    final date = asDate(j['date']) ?? DateTime.now();

    return Order(
      code: asString(j['key']),
      batch: asString(j['batch']),
      date: date,
      status: status,
      items: asList(j['items']).map((i) => OrderItem.fromJson(asMap(i))).toList(),
      address: j['address'] == null
          ? const Address(id: '', label: 'Delivery', name: '', phone: '', line1: '', area: '', city: '', zip: '', country: '')
          : Address.fromJson(asMap(j['address'])),
      payment: known ??
          PaymentMethod(methodCode, asString(j['payment_method_title'], methodCode),
              methodCode == PaymentMethod.cashOnDelivery ? 'Pay when you receive the order' : 'Online payment',
              Icons.payments_outlined, const Color(0xFF2E90FA), online: methodCode != PaymentMethod.cashOnDelivery),
      paid: asString(j['payment_status']).toLowerCase() == 'paid',
      shippingMethod: ShippingMethod.all.first,
      subtotal: asDouble(totals['items']),
      shipping: asDouble(totals['shipping']),
      discount: asDouble(totals['discount']),
      tax: asDouble(totals['tax']),
      grandTotal: asDouble(totals['total']) - cancelledItems,
      cancelledTotal: asDouble(totals['cancelled']) + cancelledItems,
      couponCode: j['coupon_code'] == null ? null : asString(j['coupon_code']),
      note: asString(j['note']),
      delivery: shipment.isEmpty ? null : Delivery.fromJson(shipment),
      trackingNumber: shipment['tracking_id'] == null ? null : asString(shipment['tracking_id']),
      history: history,
      cancellable: j['can_cancel'] == true,
      vendorName: asString(asMap(j['vendor'])['name']),
      vendorId: asInt(asMap(j['vendor'])['id']),
    );
  }
}

/// Mirrors `Refund::REFUND_STATUS_*`.
enum RefundStatus {
  pending('Pending', Color(0xFFF79009)),
  processing('Processing', Color(0xFF2E90FA)),
  rejected('Rejected', Color(0xFFF04438)),
  complete('Complete', Color(0xFF12B76A));

  final String label;
  final Color color;
  const RefundStatus(this.label, this.color);

  static RefundStatus fromLabel(String s) =>
      RefundStatus.values.firstWhere((e) => e.label.toLowerCase() == s.toLowerCase(), orElse: () => pending);
}

class RefundRequest {
  final String id;
  final String orderCode;
  final List<OrderItem> items;
  final String reason;
  final String details;
  final double amount;
  final DateTime date;
  final RefundStatus status;
  final int photoCount;

  /// Set by the store when it decides; until then [amount] is the item's total.
  final bool amountDecided;
  final int quantity;
  final bool withShipping;
  final double shipping; // the item's shipping charge
  final String paymentMethod;
  final String adminNote;
  final DateTime? processedAt;
  final bool restocked;

  /// Only from the details call: signed links that last an hour.
  final List<String> photos;
  final List<({String status, DateTime date})> history; // newest first
  const RefundRequest({
    required this.id,
    required this.orderCode,
    required this.items,
    required this.reason,
    required this.details,
    required this.amount,
    required this.date,
    required this.status,
    this.photoCount = 0,
    this.amountDecided = false,
    this.quantity = 1,
    this.withShipping = false,
    this.shipping = 0,
    this.paymentMethod = '',
    this.adminNote = '',
    this.processedAt,
    this.restocked = false,
    this.photos = const [],
    this.history = const [],
  });

  /// The part of [amount] that is for the product itself.
  double get itemAmount => withShipping ? (amount - shipping).clamp(0, amount).toDouble() : amount;
  OrderItem? get item => items.isEmpty ? null : items.first;

  factory RefundRequest.fromJson(Map<String, dynamic> j) {
    final item = asMap(j['item']);
    final reason = asString(j['reason']);
    final parts = reason.split('\n');
    return RefundRequest(
      id: asString(j['id']),
      orderCode: asString(j['order_key']),
      items: item.isEmpty
          ? const []
          : [
              OrderItem(
                key: asString(item['key']),
                productId: 0,
                name: asString(item['name']),
                image: asString(item['thumbnail']),
                price: asDouble(item['price']),
                qty: asInt(item['quantity'], 1),
                options: asString(item['variation_name']).isEmpty ? const {} : {'Variant': asString(item['variation_name'])},
                vendorId: 0,
                refundRequested: true,
              ),
            ],
      reason: parts.first,
      details: parts.skip(1).join('\n').trim(),
      amount: j['amount'] == null ? asDouble(item['total']) : asDouble(j['amount']),
      date: asDate(j['created_at']) ?? DateTime.now(),
      status: RefundStatus.fromLabel(asString(j['status'])),
      photoCount: asInt(j['photos_count']),
      amountDecided: j['amount'] != null,
      quantity: asInt(j['quantity'], asInt(item['quantity'], 1)),
      withShipping: j['with_shipping'] == true,
      shipping: asDouble(j['shipping']),
      paymentMethod: asString(j['payment_method']),
      adminNote: asString(j['admin_notes']),
      processedAt: asDate(j['processed_at']),
      restocked: j['restocked'] == true,
      photos: asList(j['photos']).map(asString).where((u) => u.isNotEmpty).toList(),
      history: [
        for (final h in asList(j['history']).map(asMap))
          if (asDate(h['date']) case final at?) (status: asString(h['status']), date: at),
      ],
    );
  }
}

// ─── Account ──────────────────────────────────────────────────────────────

class User {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String? gender;
  final DateTime? birthday;
  final String avatar;
  const User({required this.id, required this.name, required this.email, required this.phone, this.gender, this.birthday, this.avatar = ''});

  String get initials => name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0]).join().toUpperCase();
  String get firstName => name.trim().split(' ').first;

  User copyWith({String? name, String? email, String? phone, String? gender, DateTime? birthday}) => User(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        gender: gender ?? this.gender,
        birthday: birthday ?? this.birthday,
        avatar: avatar,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'email': email, 'phone': phone, 'gender': gender,
        'birthday': birthday?.toIso8601String(), 'avatar': avatar,
      };
  factory User.fromJson(Map<String, dynamic> j) => User(
        id: asInt(j['id']),
        name: asString(j['name']),
        email: asString(j['email']),
        phone: asString(j['phone']),
        gender: j['gender'] == null || asString(j['gender']).isEmpty ? null : asString(j['gender']),
        birthday: asDate(j['birthday'] ?? j['date_of_birth']),
        avatar: asString(j['avatar']),
      );
}

enum NotificationType { order, promo, system, message }

/// The tabs of the notifications page. The server filters by [name] too, so a
/// tab pages through its own notifications only.
enum NotificationTab {
  all('All'),
  unread('Unread'),
  orders('Orders'),
  offers('Offers'),
  messages('Messages');

  final String label;
  const NotificationTab(this.label);

  bool matches(AppNotification n) => switch (this) {
        all => true,
        unread => !n.read,
        orders => n.type == NotificationType.order,
        offers => n.type == NotificationType.promo,
        messages => n.type == NotificationType.message,
      };
}

/// [unread] counts all of the customer's, not only this page's.
typedef NotificationPage = ({List<AppNotification> items, bool more, int unread});

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime date;
  final NotificationType type;
  final String event; // the server's name for it: order.shipped, refund.updated…
  final String url; // the page it leads to on the website
  bool read;
  AppNotification({required this.id, required this.title, required this.body, required this.date, required this.type, this.event = '', this.url = '', this.read = false});

  /// The order it is about; null when it is about something else.
  String? get orderCode {
    if (type != NotificationType.order || event.contains('refund.')) return null;
    final fromUrl = Uri.tryParse(url)?.queryParameters['order_key'] ?? '';
    if (fromUrl.isNotEmpty) return fromUrl;
    return RegExp(r'#[A-Za-z0-9-]+').firstMatch(title)?.group(0);
  }

  /// The return it is about (the link's ?refund=); empty when unknown.
  String get refundId => event.contains('refund.') ? Uri.tryParse(url)?.queryParameters['refund'] ?? '' : '';

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final type = asString(j['type']).toLowerCase();
    return AppNotification(
      id: asString(j['id']),
      title: asString(j['title'], 'Notification'),
      body: asString(j['body']),
      date: asDate(j['created_at']) ?? DateTime.now(),
      event: type,
      url: asString(j['url']),
      type: type.contains('order') || type.contains('payment') || type.contains('refund') || type.contains('shipment')
          ? NotificationType.order
          : type.contains('message') || type.contains('conversation') || type.contains('ticket')
              ? NotificationType.message
              : type.contains('promo') || type.contains('sale') || type.contains('coupon')
                  ? NotificationType.promo
                  : NotificationType.system,
      read: j['read'] == true,
    );
  }
}

enum TicketStatus { open, answered, closed }

class TicketMessage {
  final bool fromStaff;
  final String author;
  final String text;
  final DateTime date;
  const TicketMessage({required this.fromStaff, required this.author, required this.text, required this.date});

  factory TicketMessage.fromJson(Map<String, dynamic> j) => TicketMessage(
        fromStaff: j['from_staff'] == true,
        author: asString(j['author'], j['from_staff'] == true ? 'Support' : 'You'),
        text: asString(j['message']),
        date: asDate(j['created_at']) ?? DateTime.now(),
      );
}

class SupportTicket {
  final String id; // ticket key
  final String number;
  final String subject;
  final String category;
  final String priority;
  final String? orderCode;
  final DateTime createdAt;
  TicketStatus status;
  final List<TicketMessage> messages;
  SupportTicket({
    required this.id,
    required this.subject,
    required this.category,
    required this.priority,
    required this.createdAt,
    required this.status,
    required this.messages,
    this.number = '',
    this.orderCode,
  });

  static TicketStatus statusOf(String s) => switch (s) {
        'closed' => TicketStatus.closed,
        'answered' => TicketStatus.answered,
        _ => TicketStatus.open,
      };

  factory SupportTicket.fromJson(Map<String, dynamic> j) {
    final messages = asList(j['messages']).map((m) => TicketMessage.fromJson(asMap(m))).toList();
    if (messages.isEmpty && j['last_message'] != null) messages.add(TicketMessage.fromJson(asMap(j['last_message'])));
    return SupportTicket(
      id: asString(j['key']),
      number: asString(j['number']),
      subject: asString(j['subject']),
      category: asString(j['category_label'], asString(j['category'])),
      priority: asString(j['priority_label'], asString(j['priority'])),
      createdAt: asDate(j['created_at']) ?? DateTime.now(),
      status: statusOf(asString(j['status'])),
      messages: messages,
    );
  }
}

class ChatMessage {
  final bool fromMe;
  final String text;
  final DateTime date;
  final int? productId;
  const ChatMessage({required this.fromMe, required this.text, required this.date, this.productId});

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        fromMe: j['from_me'] == true,
        text: asString(j['message']),
        date: asDate(j['created_at']) ?? DateTime.now(),
      );
}

class Conversation {
  final String id; // conversation key
  final int vendorId;
  final String vendorName;
  final List<ChatMessage> messages;
  int unread;
  Conversation({required this.id, required this.vendorId, required this.messages, this.vendorName = '', this.unread = 0});
  ChatMessage? get last => messages.isEmpty ? null : messages.last;

  factory Conversation.fromJson(Map<String, dynamic> j) {
    final messages = asList(j['messages']).map((m) => ChatMessage.fromJson(asMap(m))).toList();
    if (messages.isEmpty && j['last_message'] != null) messages.add(ChatMessage.fromJson(asMap(j['last_message'])));
    return Conversation(
      id: asString(j['key']),
      vendorId: asInt(asMap(j['vendor'])['id']),
      vendorName: asString(asMap(j['vendor'])['name']),
      messages: messages,
      unread: asInt(j['unread_count']),
    );
  }
}
