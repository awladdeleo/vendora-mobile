/// App-wide configuration.
///
/// The app talks to the Laravel JSON API (`/api/v1`). Point it at another
/// server with `--dart-define=API_BASE_URL=https://shop.example.com/api/v1`.
/// On the Android emulator the computer running Laravel is `10.0.2.2`:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1`
class AppConfig {
  static const appName = 'Vendora';
  static const tagline = 'Shop from thousands of trusted stores';
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8001/api/v1');

  /// Until `/config` answers. The real mode comes from the backend
  /// (`VENDOR_MODE` in Laravel's .env, or Settings > E-commerce).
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
