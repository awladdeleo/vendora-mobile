import '../core/config.dart';
import 'json.dart';
import 'models.dart';

/// Store settings from `GET /config`.
class StoreConfig {
  final String name;
  final String tagline;
  final String logo;
  final String email;
  final String phone;
  final String address;
  final bool multiVendor;
  final Vendor? storeVendor; // the shop itself in single-vendor mode
  final List<Currency> currencies;
  final String baseCurrency;
  final List<AppLanguage> languages;
  final List<PaymentMethod> paymentMethods;
  final bool reviewsEnabled;
  final int refundDays;
  final Map<String, String> ticketCategories; // key -> label
  final Map<String, String> ticketPriorities;

  const StoreConfig({
    required this.name,
    required this.tagline,
    required this.logo,
    required this.email,
    required this.phone,
    required this.address,
    required this.multiVendor,
    required this.storeVendor,
    required this.currencies,
    required this.baseCurrency,
    required this.languages,
    required this.paymentMethods,
    required this.reviewsEnabled,
    required this.refundDays,
    required this.ticketCategories,
    required this.ticketPriorities,
  });

  factory StoreConfig.fromJson(Map<String, dynamic> j) {
    final store = asMap(j['store']);
    final currency = asMap(j['currency']);
    final support = asMap(j['support']);
    final sv = asMap(j['store_vendor']);
    Map<String, String> labels(Object? v) => asMap(v).map((k, val) => MapEntry(k, asString(val)));

    return StoreConfig(
      name: asString(store['name'], AppConfig.appName),
      tagline: asString(store['tagline'], AppConfig.tagline),
      logo: asString(store['logo']),
      email: asString(store['email']),
      phone: asString(store['phone']),
      address: asString(store['address']),
      multiVendor: j['multi_vendor'] == true,
      storeVendor: sv.isEmpty
          ? null
          : Vendor(
              id: asInt(sv['id']),
              name: asString(store['name'], asString(sv['name'])),
              slug: asString(sv['slug']),
              tagline: asString(store['tagline']),
              description: asString(store['description']),
              color: paletteColor(asInt(sv['id'])),
              location: asString(store['address']),
              joined: DateTime.now(),
              logo: asString(store['logo']),
            ),
      currencies: asList(currency['available']).map((c) => Currency.fromJson(asMap(c))).toList(),
      baseCurrency: asString(asMap(currency['base'])['code'], 'BDT'),
      languages: asList(j['languages']).map((l) => AppLanguage(asString(asMap(l)['code']), asString(asMap(l)['name']))).toList(),
      paymentMethods: asList(j['payment_methods']).map((p) => PaymentMethod.fromJson(asMap(p))).toList(),
      reviewsEnabled: j['reviews_enabled'] != false,
      refundDays: asInt(j['refund_days']),
      ticketCategories: labels(support['categories']),
      ticketPriorities: labels(support['priorities']),
    );
  }
}

/// Everything the storefront needs to render: categories, products, stores…
class Catalog {
  final StoreConfig config;
  final List<Category> categories; // top level, each with children
  final Map<int, Category> categoryById; // top level + sub categories
  final List<Brand> brands;
  final List<Vendor> vendors;
  final List<Product> products;
  final List<PromoBanner> banners;
  final List<FlashSale> flashSales;
  final List<BlogPost> blogs;
  final List<Coupon> coupons; // the API has no public coupon list
  final List<String> popularSearches;

  Catalog({
    required this.config,
    required this.categories,
    required this.categoryById,
    required this.brands,
    required this.vendors,
    required this.products,
    required this.banners,
    required this.flashSales,
    required this.blogs,
    required this.popularSearches,
    this.coupons = const [],
  });

  late final Map<int, Product> _productById = {for (final p in products) p.id: p};
  late final Map<int, Vendor> _vendorById = {for (final v in vendors) v.id: v};
  late final Map<int, Brand> _brandById = {for (final b in brands) b.id: b};

  Product? product(int id) => _productById[id];
  Vendor? vendor(int id) => _vendorById[id] ?? config.storeVendor;
  Brand? brand(int? id) => id == null ? null : _brandById[id];
  Category? category(int id) => categoryById[id];
}
