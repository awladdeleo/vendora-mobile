/// App-wide configuration.
///
/// The app currently runs against [MockShopRepository]. When the Laravel
/// backend exposes a JSON API, implement [ShopRepository] with HTTP calls to
/// [apiBaseUrl] and switch it in `main.dart`.
class AppConfig {
  static const appName = 'Vendora';
  static const tagline = 'Shop from thousands of trusted stores';
  static const apiBaseUrl = 'http://127.0.0.1:8001/api';

  /// Default marketplace mode. Users can switch it in Settings for the demo;
  /// in production it should come from the backend `multivendor` setting.
  static const defaultMultiVendor = true;

  static const vatRate = 0.05;
  static const freeShippingThreshold = 50.0;
  static const maxCompare = 4;

  static const demoEmail = 'demo@vendora.com';
  static const demoPassword = '123456';
}

class Currency {
  final String code;
  final String symbol;
  final double rate; // relative to USD (base currency)
  const Currency(this.code, this.symbol, this.rate);

  static const all = [
    Currency('USD', r'$', 1),
    Currency('BDT', '৳', 120),
    Currency('INR', '₹', 84),
    Currency('EUR', '€', 0.92),
  ];
}

class AppLanguage {
  final String code;
  final String name;
  const AppLanguage(this.code, this.name);

  /// Mirrors `config('app.frontend_locales')` on the backend.
  static const all = [
    AppLanguage('en', 'English'),
    AppLanguage('bn', 'বাংলা'),
    AppLanguage('hi', 'हिन्दी'),
  ];
}
