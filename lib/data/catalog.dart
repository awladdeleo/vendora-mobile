import '../core/config.dart';
import '../core/theme.dart';
import 'json.dart';
import 'models.dart';

/// A country the phone-code sign-in accepts (`phone_login_countries`).
class PhoneCountry {
  final String dialCode; // "+880"
  final String iso; // "BD"
  final String name;
  const PhoneCountry(this.dialCode, this.iso, this.name);

  static const fallback = [PhoneCountry('+880', 'BD', 'Bangladesh')];

  /// The flag from the ISO code (regional indicator letters).
  String get flag => iso.length == 2 ? String.fromCharCodes(iso.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 65)) : '';
}

/// Store settings from `GET /config`.
class StoreConfig {
  final String name;
  final String tagline;
  final String logo;
  final String mobileLogo; // Settings > General > Mobile app logo; empty = the app's own logo
  final String mobileHeaderLogo; // Settings > General > Mobile Header logo
  final StoreTheme theme; // the website's colours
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
  final List<PhoneCountry> phoneCountries; // countries the phone-code sign-in accepts
  final Set<String> socialLogins; // Settings > Social login: 'google' / 'facebook' that are on and have their keys
  final PromoBanner? flashBanner; // Appearance > Flash sale page
  final PromoBanner? shopBanner; // Appearance > Shop: on the shop page and categories without a banner
  final PromoBanner? brandBanner; // Appearance > Store pages: brands without a banner

  const StoreConfig({
    required this.name,
    required this.tagline,
    required this.logo,
    this.mobileLogo = '',
    this.mobileHeaderLogo = '',
    this.theme = StoreTheme.fallback,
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
    this.phoneCountries = PhoneCountry.fallback,
    this.socialLogins = const {},
    this.flashBanner,
    this.shopBanner,
    this.brandBanner,
  });

  factory StoreConfig.fromJson(Map<String, dynamic> j) {
    if (j['image_sizes'] is Map) ImageShapes.apply(asMap(j['image_sizes']));
    final store = asMap(j['store']);
    final currency = asMap(j['currency']);
    final support = asMap(j['support']);
    final sv = asMap(j['store_vendor']);
    Map<String, String> labels(Object? v) => asMap(v).map((k, val) => MapEntry(k, asString(val)));
    final pageBanners = asMap(j['page_banners']);
    PromoBanner? pageBanner(String key) {
      final b = asMap(pageBanners[key]);
      return asString(b['image']).isEmpty ? null : PromoBanner.fromJson(b, AppColors.saleGradient);
    }


    return StoreConfig(
      name: asString(store['name'], AppConfig.appName),
      tagline: asString(store['tagline'], AppConfig.tagline),
      logo: asString(store['logo']),
      mobileLogo: asString(store['mobile_logo']),
      mobileHeaderLogo: asString(store['mobile_header_logo']),
      theme: j['theme'] is Map ? StoreTheme.fromJson(asMap(j['theme'])) : StoreTheme.fallback,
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
      phoneCountries: () {
        final list = asList(j['phone_login_countries'])
            .map((c) => asMap(c))
            .map((c) => PhoneCountry(asString(c['dial_code']), asString(c['iso']), asString(c['name'])))
            .where((c) => c.dialCode.isNotEmpty)
            .toList();
        return list.isEmpty ? PhoneCountry.fallback : list;
      }(),
      socialLogins: {for (final e in asMap(j['social_login']).entries) if (e.value == true) e.key},
      flashBanner: pageBanner('flash_sale'),
      shopBanner: pageBanner('shop'),
      brandBanner: pageBanner('brand'),
    );
  }
}

/// One page of products from the server.
class ProductPage {
  final List<Product> items;
  final int page;
  final int lastPage;
  final int total;
  final ProductFacets? facets;
  const ProductPage({this.items = const [], this.page = 1, this.lastPage = 1, this.total = 0, this.facets});
}

/// What the filter sheet can offer for a set of products.
class ProductFacets {
  final double priceMin;
  final double priceMax;
  final Set<int> brandIds;
  final Set<int> vendorIds;
  final Set<int> categoryIds;
  const ProductFacets({this.priceMin = 0, this.priceMax = 0, this.brandIds = const {}, this.vendorIds = const {}, this.categoryIds = const {}});
}

/// One page of a product's reviews, with the totals of all of them.
class ReviewPage {
  final List<Review> items;
  final int page;
  final int lastPage;
  final double average;
  final int count;
  final Map<int, int> stars; // 5..1 → how many
  const ReviewPage({this.items = const [], this.page = 1, this.lastPage = 1, this.average = 0, this.count = 0, this.stars = const {}});
}

/// Everything the storefront needs to render: categories, products, stores…
/// One section of the home page, as arranged on the website (Appearance > Home).
class HomeSection {
  final String type; // main_slider, features, categories, flash_sale, products, banners, masonry, vendors, brands, blogs
  final String title;
  final List<int> ids; // products, categories, stores, brands or posts, by type
  final int? categoryId;
  final int? flashSaleId;
  final List<PromoBanner> banners;
  final List<(String, String)> features; // title, subtitle
  const HomeSection(this.type, {this.title = '', this.ids = const [], this.categoryId, this.flashSaleId, this.banners = const [], this.features = const []});
}

class Catalog {
  final StoreConfig config;
  final List<Category> categories; // top level, each with children
  final Map<int, Category> categoryById; // top level + sub categories
  final List<Brand> brands;
  final List<Vendor> vendors;
  final List<PromoBanner> banners; // the slides of the website's main slider
  final HomeSlider? slider; // that slider's layout: image shape and side ads
  List<FlashSale> flashSales; // refreshed while the app runs: sales are added any time
  final List<BlogPost> blogs;
  final List<Coupon> coupons; // the API has no public coupon list
  final List<String> popularSearches;
  final List<HomeSection> sections; // empty when the server doesn't send them

  Catalog({
    required this.config,
    required this.categories,
    required this.categoryById,
    required this.brands,
    required this.vendors,
    List<Product> products = const [],
    this.latest = const [],
    this.popular = const [],
    this.totalProducts = 0,
    required this.banners,
    this.slider,
    required this.flashSales,
    required this.blogs,
    required this.popularSearches,
    this.sections = const [],
    this.coupons = const [],
  }) {
    keep(products);
  }

  /// Only the products fetched so far; the store's full list stays on the server.
  final Map<int, Product> _productById = {};
  List<Product> get products => List.unmodifiable(_productById.values);

  final List<Product> latest; // newest first, the first few
  final List<Product> popular; // best selling, the first few
  final int totalProducts;

  /// Remembers fetched products so ids (cart, wishlist…) can be resolved.
  void keep(Iterable<Product> list) {
    for (final p in list) {
      _productById[p.id] = p;
    }
  }
  late final Map<int, Vendor> _vendorById = {for (final v in vendors) v.id: v};
  late final Map<int, Brand> _brandById = {for (final b in brands) b.id: b};

  Product? product(int id) => _productById[id];
  Vendor? vendor(int id) => _vendorById[id] ?? config.storeVendor;
  Brand? brand(int? id) => id == null ? null : _brandById[id];
  Category? category(int id) => categoryById[id];
}
