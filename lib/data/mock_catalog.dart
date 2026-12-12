import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'models.dart';
import 'seed_products.dart';

/// Everything the storefront needs to render: categories, products, stores…
class Catalog {
  final List<Category> categories; // top level, each with children
  final Map<int, Category> categoryById; // top level + sub categories
  final List<Brand> brands;
  final List<Vendor> vendors;
  final List<Product> products;
  final List<PromoBanner> banners;
  final List<FlashSale> flashSales;
  final List<BlogPost> blogs;
  final List<Coupon> coupons;
  final List<String> popularSearches;

  Catalog({
    required this.categories,
    required this.categoryById,
    required this.brands,
    required this.vendors,
    required this.products,
    required this.banners,
    required this.flashSales,
    required this.blogs,
    required this.coupons,
    required this.popularSearches,
  });

  late final Map<int, Product> _productById = {for (final p in products) p.id: p};
  late final Map<int, Vendor> _vendorById = {for (final v in vendors) v.id: v};
  late final Map<int, Brand> _brandById = {for (final b in brands) b.id: b};

  Product? product(int id) => _productById[id];
  Vendor? vendor(int id) => _vendorById[id];
  Brand? brand(int? id) => id == null ? null : _brandById[id];
  Category? category(int id) => categoryById[id];
}

class _TopCat {
  final int id;
  final String name;
  final IconData icon;
  final Color color;
  final List<String> subs;
  final int vendorId;
  const _TopCat(this.id, this.name, this.icon, this.color, this.subs, this.vendorId);
}

const _topCats = [
  _TopCat(1, 'Electronics', Icons.devices_other_outlined, Color(0xFF2E90FA),
      ['smartphones', 'laptops', 'tablets', 'mobile-accessories'], 1),
  _TopCat(2, "Men's Fashion", Icons.checkroom_outlined, Color(0xFF344054),
      ['mens-shirts', 'mens-shoes', 'mens-watches'], 2),
  _TopCat(3, "Women's Fashion", Icons.shopping_bag_outlined, Color(0xFFEE46BC),
      ['tops', 'womens-dresses', 'womens-shoes', 'womens-bags', 'womens-jewellery', 'womens-watches'], 3),
  _TopCat(4, 'Beauty & Care', Icons.spa_outlined, Color(0xFFF63D68), ['beauty', 'fragrances', 'skin-care'], 4),
  _TopCat(5, 'Home & Living', Icons.chair_outlined, Color(0xFFB54708), ['furniture', 'home-decoration'], 5),
  _TopCat(6, 'Kitchen', Icons.soup_kitchen_outlined, Color(0xFF7A5AF8), ['kitchen-accessories'], 5),
  _TopCat(7, 'Groceries', Icons.local_grocery_store_outlined, Color(0xFF12B76A), ['groceries'], 6),
  _TopCat(8, 'Sports', Icons.sports_basketball_outlined, Color(0xFFF79009), ['sports-accessories'], 7),
  _TopCat(9, 'Accessories', Icons.watch_outlined, Color(0xFF0BA5EC), ['sunglasses'], 2),
];

const _subNames = {
  'smartphones': 'Smartphones',
  'laptops': 'Laptops',
  'tablets': 'Tablets',
  'mobile-accessories': 'Mobile Accessories',
  'mens-shirts': 'Shirts',
  'mens-shoes': 'Shoes',
  'mens-watches': 'Watches',
  'tops': 'Tops',
  'womens-dresses': 'Dresses',
  'womens-shoes': 'Shoes',
  'womens-bags': 'Bags',
  'womens-jewellery': 'Jewellery',
  'womens-watches': 'Watches',
  'beauty': 'Makeup',
  'fragrances': 'Fragrances',
  'skin-care': 'Skin Care',
  'furniture': 'Furniture',
  'home-decoration': 'Home Decor',
  'kitchen-accessories': 'Kitchen Tools',
  'groceries': 'Fresh & Pantry',
  'sports-accessories': 'Sports Gear',
  'sunglasses': 'Sunglasses',
};

const _palette = [
  Color(0xFF5B3DF5), Color(0xFF12B76A), Color(0xFFF79009), Color(0xFFEE46BC), Color(0xFF2E90FA),
  Color(0xFFF04438), Color(0xFF0BA5EC), Color(0xFF7A5AF8), Color(0xFF344054), Color(0xFFB54708),
];

const _black = OptionValue('Black', color: Color(0xFF1D1D1F));
const _white = OptionValue('White', color: Color(0xFFF5F5F7));
const _blue = OptionValue('Blue', color: Color(0xFF2E5BFF));
const _red = OptionValue('Red', color: Color(0xFFE5484D));
const _green = OptionValue('Olive', color: Color(0xFF6B7F3A));
const _silver = OptionValue('Silver', color: Color(0xFFC0C4CC));
const _pink = OptionValue('Rose', color: Color(0xFFF78FB3));
const _beige = OptionValue('Beige', color: Color(0xFFD9C3A5));

List<ProductOption> _optionsFor(String sub) {
  switch (sub) {
    case 'mens-shirts':
      return const [
        ProductOption('Size', [OptionValue('S'), OptionValue('M'), OptionValue('L'), OptionValue('XL', priceDelta: 2)]),
        ProductOption('Color', [_blue, _white, _black, _green]),
      ];
    case 'tops':
    case 'womens-dresses':
      return const [
        ProductOption('Size', [OptionValue('XS'), OptionValue('S'), OptionValue('M'), OptionValue('L')]),
        ProductOption('Color', [_pink, _beige, _black]),
      ];
    case 'mens-shoes':
    case 'womens-shoes':
      return const [
        ProductOption('Size', [OptionValue('38'), OptionValue('39'), OptionValue('40'), OptionValue('41'), OptionValue('42'), OptionValue('43')]),
        ProductOption('Color', [_black, _white, _red]),
      ];
    case 'smartphones':
      return const [
        ProductOption('Storage', [OptionValue('128GB'), OptionValue('256GB', priceDelta: 60), OptionValue('512GB', priceDelta: 140)]),
        ProductOption('Color', [_black, _silver, _blue]),
      ];
    case 'laptops':
      return const [
        ProductOption('Configuration', [OptionValue('16GB / 512GB'), OptionValue('32GB / 1TB', priceDelta: 250)]),
      ];
    case 'tablets':
      return const [
        ProductOption('Storage', [OptionValue('64GB'), OptionValue('256GB', priceDelta: 80)]),
        ProductOption('Color', [_silver, _black]),
      ];
    case 'mens-watches':
    case 'womens-watches':
      return const [
        ProductOption('Strap', [OptionValue('Leather'), OptionValue('Steel', priceDelta: 20)]),
      ];
    case 'womens-bags':
      return const [ProductOption('Color', [_black, _beige, _red])];
    default:
      return const [];
  }
}

Catalog buildDemoCatalog() {
  final now = DateTime.now();
  final raw = (jsonDecode(kSeedProductsJson) as List).cast<Map<String, dynamic>>();

  // Categories
  final categories = <Category>[];
  final byId = <int, Category>{};
  final subBySlug = <String, Category>{};
  final topOfSub = <String, _TopCat>{};
  var subId = 100;
  for (final t in _topCats) {
    final c = Category(id: t.id, name: t.name, slug: t.name.toLowerCase().replaceAll(RegExp(r"[^a-z]+"), '-'), icon: t.icon, color: t.color);
    categories.add(c);
    byId[c.id] = c;
    for (final s in t.subs) {
      final sc = Category(id: ++subId, name: _subNames[s] ?? s, slug: s, icon: t.icon, color: t.color, parentId: t.id);
      c.children.add(sc);
      byId[sc.id] = sc;
      subBySlug[s] = sc;
      topOfSub[s] = t;
    }
  }

  // Vendors
  final vendors = <Vendor>[
    Vendor(id: 1, name: 'TechNest', slug: 'technest', tagline: 'Gadgets & electronics, officially warranted',
        description: 'TechNest is an authorised reseller of leading electronics brands. Every device ships sealed with official warranty and free tech support for 30 days.',
        color: const Color(0xFF2E90FA), location: 'Dhaka, Bangladesh', joined: DateTime(2021, 3, 14), followers: 18240, responseRate: 98, shipsIn: '24 hours'),
    Vendor(id: 2, name: 'Urban Threads', slug: 'urban-threads', tagline: "Everyday menswear & accessories",
        description: 'Contemporary menswear made from breathable, sustainable fabrics. Free exchanges within 14 days.',
        color: const Color(0xFF344054), location: 'Chattogram, Bangladesh', joined: DateTime(2022, 1, 9), followers: 9340, responseRate: 94, shipsIn: '1-2 days'),
    Vendor(id: 3, name: 'Bella Boutique', slug: 'bella-boutique', tagline: 'Curated fashion for her',
        description: 'Handpicked dresses, bags, shoes and jewellery from independent designers around the world.',
        color: const Color(0xFFEE46BC), location: 'Kolkata, India', joined: DateTime(2021, 11, 2), followers: 22110, responseRate: 96, shipsIn: '1-3 days'),
    Vendor(id: 4, name: 'GlowUp Beauty', slug: 'glowup-beauty', tagline: '100% authentic beauty & fragrance',
        description: 'Authentic makeup, skincare and fragrances sourced directly from brands. Cruelty-free picks marked in every listing.',
        color: const Color(0xFFF63D68), location: 'Dhaka, Bangladesh', joined: DateTime(2022, 6, 21), followers: 15870, responseRate: 97, shipsIn: '24 hours'),
    Vendor(id: 5, name: 'Casa Living', slug: 'casa-living', tagline: 'Furniture, decor & kitchen essentials',
        description: 'Design-led furniture, decor and kitchenware for modern homes. Bulky items include free doorstep assembly.',
        color: const Color(0xFFB54708), location: 'Sylhet, Bangladesh', joined: DateTime(2020, 8, 30), followers: 7620, responseRate: 91, shipsIn: '2-4 days'),
    Vendor(id: 6, name: 'FreshCart Market', slug: 'freshcart-market', tagline: 'Farm-fresh groceries, delivered daily',
        description: 'Fresh produce, meat and pantry staples delivered the same day in selected cities. Wholesale pricing on bulk orders.',
        color: const Color(0xFF12B76A), location: 'Dhaka, Bangladesh', joined: DateTime(2023, 2, 1), followers: 30450, responseRate: 99, shipsIn: 'Same day'),
    Vendor(id: 7, name: 'ProSport Hub', slug: 'prosport-hub', tagline: 'Gear up for every game',
        description: 'Sports equipment and accessories for football, cricket, tennis, basketball and more.',
        color: const Color(0xFFF79009), location: 'Khulna, Bangladesh', joined: DateTime(2022, 10, 17), followers: 5480, responseRate: 93, shipsIn: '1-2 days'),
  ];
  final vendorById = {for (final v in vendors) v.id: v};

  // Brands + products
  final brands = <String, Brand>{};
  final products = <Product>[];
  var reviewId = 0;
  for (final j in raw) {
    final sub = j['category'] as String;
    final top = topOfSub[sub];
    final subCat = subBySlug[sub];
    if (top == null || subCat == null) continue;
    final id = j['id'] as int;

    final brandName = j['brand'] as String?;
    Brand? brand;
    if (brandName != null && brandName.isNotEmpty) {
      brand = brands.putIfAbsent(brandName, () => Brand(id: brands.length + 1, name: brandName, color: _palette[brands.length % _palette.length]));
      brand.productCount++;
    }

    final dp = (j['discountPercentage'] as num).toDouble().roundToDouble();
    final price = (j['price'] as num).toDouble();
    final dims = j['dimensions'] as Map<String, dynamic>?;
    final reviews = (j['reviews'] as List).map((r) {
      return Review(
        id: ++reviewId,
        userName: r['name'],
        rating: (r['rating'] as num).toDouble(),
        comment: r['comment'],
        date: now.subtract(Duration(days: (reviewId * 7) % 120 + 1)),
        vendorReply: reviewId % 4 == 0 ? 'Thank you for your feedback! We are glad you are enjoying it.' : null,
      );
    }).toList();

    final images = (j['images'] as List).cast<String>();
    final p = Product(
      id: id,
      name: j['title'],
      description: j['description'],
      categoryId: top.id,
      subCategoryId: subCat.id,
      brandId: brand?.id,
      vendorId: top.vendorId,
      price: price,
      discountPercent: dp >= 8 ? dp : 0,
      stock: j['stock'] as int,
      tags: (j['tags'] as List).cast<String>(),
      images: images.isEmpty ? [j['thumbnail']] : images,
      thumbnail: j['thumbnail'],
      sku: j['sku'] ?? 'SKU-$id',
      specs: {
        if (brand != null) 'Brand': brand.name,
        'SKU': j['sku'] ?? 'SKU-$id',
        'Weight': '${j['weight']} kg',
        if (dims != null) 'Dimensions': '${dims['width']} × ${dims['height']} × ${dims['depth']} cm',
        'Warranty': j['warrantyInformation'] ?? 'No warranty',
        'Category': subCat.name,
      },
      warranty: j['warrantyInformation'] ?? 'No warranty',
      shippingInfo: j['shippingInformation'] ?? 'Ships in 3-5 days',
      returnPolicy: j['returnPolicy'] ?? 'No returns',
      minOrderQty: 1,
      options: _optionsFor(sub),
      wholesale: (sub == 'groceries' || sub == 'kitchen-accessories')
          ? const [WholesaleTier(5, 5), WholesaleTier(10, 10), WholesaleTier(25, 15)]
          : const [],
      sold: (id * 37) % 900 + 12,
      createdAt: now.subtract(Duration(days: (id * 13) % 120)),
      freeShipping: price >= 50 || id % 4 == 0,
      reviews: reviews,
      rating: (j['rating'] as num).toDouble(),
    );
    products.add(p);

    subCat.productCount++;
    byId[top.id]!.productCount++;
    if (subCat.image.isEmpty) subCat.image = p.thumbnail;
    if (byId[top.id]!.image.isEmpty) byId[top.id]!.image = p.thumbnail;
    final v = vendorById[top.vendorId]!;
    v.productCount++;
    v.reviewCount += reviews.length;
    v.rating += p.rating;
    if (v.banner.isEmpty) v.banner = images.isNotEmpty ? images.first : p.thumbnail;
  }
  for (final v in vendors) {
    if (v.productCount > 0) v.rating = double.parse((v.rating / v.productCount).toStringAsFixed(1));
  }

  Product firstOf(String sub) => products.firstWhere((p) => p.subCategoryId == subBySlug[sub]!.id);
  List<int> pick(int every, int offset, int count) {
    final ids = <int>[];
    for (var i = offset; i < products.length && ids.length < count; i += every) {
      ids.add(products[i].id);
    }
    return ids;
  }

  // Flash sales
  final flashSales = [
    FlashSale(
      id: 1,
      title: 'Mega Flash Sale',
      subtitle: 'Up to 60% off · limited stock',
      startsAt: now.subtract(const Duration(hours: 3)),
      endsAt: now.add(const Duration(hours: 5, minutes: 23, seconds: 40)),
      productIds: pick(11, 2, 12),
      gradient: AppColors.saleGradient,
    ),
    FlashSale(
      id: 2,
      title: 'Weekend Deals',
      subtitle: 'Extra savings all weekend long',
      startsAt: now.subtract(const Duration(days: 1)),
      endsAt: now.add(const Duration(days: 2, hours: 4)),
      productIds: pick(13, 7, 10),
      gradient: const LinearGradient(colors: [Color(0xFF0BA5EC), Color(0xFF5B3DF5)]),
    ),
    FlashSale(
      id: 3,
      title: 'Year-End Mega Sale',
      subtitle: 'Starts soon — set a reminder',
      startsAt: now.add(const Duration(days: 3)),
      endsAt: now.add(const Duration(days: 6)),
      productIds: pick(9, 4, 10),
      gradient: const LinearGradient(colors: [Color(0xFF12B76A), Color(0xFF0E9384)]),
    ),
  ];
  final productById = {for (final p in products) p.id: p};
  for (final fs in flashSales.where((f) => f.active)) {
    for (final (i, pid) in fs.productIds.indexed) {
      final p = productById[pid]!;
      if (p.flash != null) continue;
      final total = 40 + (pid % 5) * 20;
      p.flash = FlashDeal(
        flashSaleId: fs.id,
        discountPercent: fs.id == 1 ? 25.0 + (i % 5) * 7 : 15.0 + (i % 3) * 5,
        endsAt: fs.endsAt,
        totalStock: total,
        sold: (total * (0.35 + (pid % 6) * 0.1)).round().clamp(1, total - 1),
      );
    }
  }

  final banners = [
    PromoBanner(
      title: 'Mega Flash Sale',
      subtitle: 'Up to 60% off on top picks. Hurry, limited stock!',
      cta: 'Shop now',
      image: firstOf('smartphones').thumbnail,
      gradient: const LinearGradient(colors: [Color(0xFF6A4BFF), Color(0xFF9B3BF5)]),
      action: BannerAction.flashSale,
      value: '1',
    ),
    PromoBanner(
      title: 'New Season Styles',
      subtitle: 'Fresh arrivals from Bella Boutique & more',
      cta: 'Explore',
      image: firstOf('womens-dresses').thumbnail,
      gradient: const LinearGradient(colors: [Color(0xFFFF6B9A), Color(0xFFFF8A4C)]),
      action: BannerAction.category,
      value: '3',
    ),
    PromoBanner(
      title: 'Fresh Groceries',
      subtitle: 'Same-day delivery. Bulk pricing from 5 items',
      cta: 'Order now',
      image: firstOf('groceries').thumbnail,
      gradient: const LinearGradient(colors: [Color(0xFF12B76A), Color(0xFF0E9384)]),
      action: BannerAction.category,
      value: '7',
    ),
    PromoBanner(
      title: 'Home Makeover',
      subtitle: 'Furniture & decor up to 40% off',
      cta: 'Discover',
      image: firstOf('furniture').thumbnail,
      gradient: const LinearGradient(colors: [Color(0xFFF79009), Color(0xFFDC6803)]),
      action: BannerAction.category,
      value: '5',
    ),
  ];

  final blogs = [
    BlogPost(
      id: 1,
      title: '10 Smartphone Features That Actually Matter in 2026',
      category: 'Tech',
      image: firstOf('smartphones').images.first,
      excerpt: 'Megapixels and benchmark scores are not the whole story. Here is what to look for when you upgrade.',
      content: _lorem('choosing a phone'),
      author: 'Nadia Rahman',
      date: now.subtract(const Duration(days: 3)),
      readMinutes: 6,
    ),
    BlogPost(
      id: 2,
      title: 'Building a Capsule Wardrobe on a Budget',
      category: 'Fashion',
      image: firstOf('tops').images.first,
      excerpt: 'Twelve versatile pieces, endless outfits. A practical guide to buying less and dressing better.',
      content: _lorem('a capsule wardrobe'),
      author: 'Arif Hossain',
      date: now.subtract(const Duration(days: 9)),
      readMinutes: 5,
    ),
    BlogPost(
      id: 3,
      title: 'A Simple Skincare Routine for Busy Mornings',
      category: 'Beauty',
      image: firstOf('skin-care').images.first,
      excerpt: 'Cleanse, treat, moisturise, protect. Four steps, five minutes, glowing skin.',
      content: _lorem('a skincare routine'),
      author: 'Priya Sen',
      date: now.subtract(const Duration(days: 16)),
      readMinutes: 4,
    ),
    BlogPost(
      id: 4,
      title: 'Small Space, Big Style: Decor Ideas for Apartments',
      category: 'Home',
      image: firstOf('home-decoration').images.first,
      excerpt: 'Mirrors, multi-purpose furniture and smart lighting can transform even the tiniest room.',
      content: _lorem('decorating small spaces'),
      author: 'Tanvir Ahmed',
      date: now.subtract(const Duration(days: 25)),
      readMinutes: 7,
    ),
  ];

  final coupons = [
    Coupon(code: 'WELCOME10', title: '10% off your first order', type: CouponType.percent, value: 10, minSpend: 20, maxDiscount: 15, expiresAt: now.add(const Duration(days: 30))),
    Coupon(code: 'SAVE5', title: r'$5 off orders over $30', type: CouponType.fixed, value: 5, minSpend: 30, expiresAt: now.add(const Duration(days: 12))),
    Coupon(code: 'FREESHIP', title: 'Free shipping over \$25', type: CouponType.freeShipping, value: 0, minSpend: 25, expiresAt: now.add(const Duration(days: 7))),
    Coupon(code: 'TECH15', title: '15% off at TechNest', type: CouponType.percent, value: 15, minSpend: 100, maxDiscount: 60, expiresAt: now.add(const Duration(days: 20)), vendorId: 1),
    Coupon(code: 'GLOW20', title: '20% off at GlowUp Beauty', type: CouponType.percent, value: 20, minSpend: 15, maxDiscount: 20, expiresAt: now.add(const Duration(days: 5)), vendorId: 4),
    Coupon(code: 'SUMMER25', title: '25% off (expired)', type: CouponType.percent, value: 25, minSpend: 0, expiresAt: now.subtract(const Duration(days: 40))),
  ];

  final brandList = brands.values.toList()..sort((a, b) => b.productCount.compareTo(a.productCount));

  return Catalog(
    categories: categories,
    categoryById: byId,
    brands: brandList,
    vendors: vendors,
    products: products,
    banners: banners,
    flashSales: flashSales,
    blogs: blogs,
    coupons: coupons,
    popularSearches: const ['iPhone', 'Laptop', 'Sneakers', 'Perfume', 'Watch', 'Sofa', 'Dress', 'Sunglasses', 'Apple'],
  );
}

String _lorem(String topic) => '''
When it comes to $topic, the best decisions start with knowing what you actually need. Before you add anything to your cart, take a minute to write down how you will use it day to day — that list will save you money and regret.

Start with the essentials

Focus on quality over quantity. A few well-made pieces will outlast a dozen cheap alternatives, and they usually look and perform better too. Read reviews from verified buyers, compare specifications side by side, and pay attention to warranty and return policies.

Compare before you commit

Use the compare tool to put up to four products next to each other. Look at price per unit, ratings, and what other shoppers say about durability. Sellers with high response rates and fast shipping times are worth a small premium.

Watch for deals

Flash sales and store coupons can take a big bite out of the price. Follow your favourite stores to get notified when they run promotions, and add items to your wishlist so you can act quickly when prices drop.

Final thoughts

There is no single right answer — the best choice is the one that fits your life. Take your time, ask sellers questions through chat, and enjoy the process.''';
