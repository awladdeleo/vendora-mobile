/// App-wide configuration.
///
/// The app talks to the Laravel JSON API (`/api/v1`) of the live shop. To try
/// another server (e.g. Laravel on this computer, reached over `adb reverse tcp:8001 tcp:8001`):
/// `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8001/api/v1`
/// (on the Android emulator the computer is `10.0.2.2`).
class AppConfig {
  static const appName = 'Vendora';
  static const tagline = 'Shop from thousands of trusted stores';
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://shop.harmonyhuebd.com/api/v1');

  /// Until `/config` answers. The real mode comes from the backend
  /// (Settings > E-commerce on the website).
  static const defaultMultiVendor = true;

  static const maxCompare = 4;
}

/// A currency the store sells in. Prices from the API are in the store's base
/// currency; `rate` converts them (shown amount = price × rate).
class Currency {
  final String code;
  final String symbol;
  final double rate;
  const Currency(this.code, this.symbol, this.rate);

  /// Filled from `GET /config` (currency.available).
  static List<Currency> all = [const Currency('BDT', '৳', 1)];

  factory Currency.fromJson(Map<String, dynamic> j) =>
      Currency(j['code'] as String, (j['symbol'] ?? j['code']) as String, (j['exchange_rate'] as num?)?.toDouble() ?? 1);
}

class AppLanguage {
  final String code;
  final String name;
  const AppLanguage(this.code, this.name);

  /// Filled from `GET /config` (languages); mirrors `config('app.frontend_locales')`.
  static List<AppLanguage> all = const [
    AppLanguage('en', 'English'),
    AppLanguage('bn', 'বাংলা'),
    AppLanguage('hi', 'हिन्दी'),
  ];
}

/// The shape (width / height) each kind of image is uploaded at, from `GET /config`
/// (`image_sizes`, the website's config/image-sizes.php). Images are drawn in boxes of
/// these shapes with BoxFit.contain, so they show whole and fill the box.
class ImageShapes {
  static double product = 936 / 1056;
  static double category = 1;
  static double brand = 1;
  static double vendorLogo = 1;
  static double blogThumbnail = 590 / 380;
  static double categoryBanner = 1250 / 260;
  static double brandBanner = 1250 / 260;

  static void apply(Map<String, dynamic> sizes) {
    double of(String key, double fallback) {
      final v = sizes[key];
      final r = v is Map ? v['aspect_ratio'] : null;
      return r is num && r > 0 ? r.toDouble() : fallback;
    }

    product = of('product_image', product);
    category = of('category_logo', category);
    brand = of('brand_logo', brand);
    vendorLogo = of('vendor_logo', vendorLogo);
    blogThumbnail = of('blog_thumbnail', blogThumbnail);
    categoryBanner = of('category_banner', categoryBanner);
    brandBanner = of('brand_banner', brandBanner);
  }
}
