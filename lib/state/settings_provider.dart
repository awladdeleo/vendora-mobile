import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/repository.dart';

class SettingsProvider extends ChangeNotifier {
  final SharedPreferences _prefs;
  final ShopRepository _repo;

  SettingsProvider(this._prefs, this._repo) {
    themeMode = ThemeMode.values[_prefs.getInt('themeMode') ?? 0];
    // the store's colours, logo and name from the last /config, so the splash looks right at once
    try {
      final cached = _prefs.getString('storeTheme');
      if (cached != null) storeColors = StoreTheme.fromJson(jsonDecode(cached) as Map<String, dynamic>);
    } catch (_) {}
    themePreset = _prefs.getString('themePreset') ?? '';
    _applyColors();
    storeName = _prefs.getString('storeName') ?? AppConfig.appName;
    storeTagline = _prefs.getString('storeTagline') ?? AppConfig.tagline;
    mobileLogo = _prefs.getString('mobileLogo') ?? '';
    mobileHeaderLogo = _prefs.getString('mobileHeaderLogo') ?? '';
    // the store decides (Settings > E-commerce on the website); this is the last known answer
    multiVendor = _prefs.getBool('multiVendor') ?? AppConfig.defaultMultiVendor;
    languageCode = _prefs.getString('language') ?? 'en';
    final code = _prefs.getString('currency') ?? Currency.all.first.code;
    currency = Currency.all.firstWhere((c) => c.code == code, orElse: () => Currency.all.first);
    onboardingSeen = _prefs.getBool('onboardingSeen') ?? false;
    recentSearches = _prefs.getStringList('recentSearches') ?? [];
    pushNotifications = _prefs.getBool('push') ?? true;
    emailNotifications = _prefs.getBool('emailNotif') ?? true;
    _buildFormatter();
    _repo.setLocale(languageCode);
    _repo.setCurrency(currency.code);
  }

  StoreConfig? store;

  /// Applies `GET /config`: vendor mode, currencies, languages, payment methods.
  void applyConfig(StoreConfig c) {
    store = c;
    storeColors = c.theme;
    _applyColors();
    themeVersion++;
    storeName = c.name;
    storeTagline = c.tagline;
    mobileLogo = c.mobileLogo;
    mobileHeaderLogo = c.mobileHeaderLogo;
    _prefs.setString('storeTheme', jsonEncode(c.theme.toJson()));
    _prefs.setString('storeName', storeName);
    _prefs.setString('storeTagline', storeTagline);
    _prefs.setString('mobileLogo', mobileLogo);
    _prefs.setString('mobileHeaderLogo', mobileHeaderLogo);
    multiVendor = c.multiVendor;
    _prefs.setBool('multiVendor', multiVendor);
    if (c.currencies.isNotEmpty) Currency.all = c.currencies;
    if (c.languages.isNotEmpty) AppLanguage.all = c.languages;
    if (c.paymentMethods.isNotEmpty) PaymentMethod.all = c.paymentMethods;
    final saved = _prefs.getString('currency');
    currency = Currency.all.firstWhere((x) => x.code == (saved ?? c.baseCurrency),
        orElse: () => Currency.all.firstWhere((x) => x.code == c.baseCurrency, orElse: () => Currency.all.first));
    if (!AppLanguage.all.any((l) => l.code == languageCode)) languageCode = AppLanguage.all.first.code;
    _repo.setLocale(languageCode);
    _repo.setCurrency(currency.code);
    _buildFormatter();
    notifyListeners();
  }

  /// Bumped when the colours change, so the app rebuilds its theme.
  int themeVersion = 0;

  /// The store's own colours (Appearance > Colours on the website).
  StoreTheme storeColors = StoreTheme.fallback;

  /// The colour set the customer picked; empty = the store's own.
  late String themePreset;

  void _applyColors() => AppColors.apply(ThemePreset.find(themePreset)?.theme ?? storeColors);

  void setThemePreset(String id) {
    themePreset = id;
    _prefs.setString('themePreset', id);
    _applyColors();
    themeVersion++;
    notifyListeners();
  }
  late String storeName;
  late String storeTagline;
  late String mobileLogo; // empty = the app's own logo (assets/logo.png)
  late String mobileHeaderLogo; // empty = the app's mark and the store name

  late ThemeMode themeMode;
  late bool multiVendor;
  late String languageCode;
  late Currency currency;
  late bool onboardingSeen;
  late List<String> recentSearches;
  late bool pushNotifications;
  late bool emailNotifications;
  late NumberFormat _fmt;

  void _buildFormatter() {
    _fmt = NumberFormat.currency(symbol: '${currency.symbol} ', decimalDigits: 2);
  }

  /// [amount] is in the store's base currency.
  String money(double amount) {
    final s = _fmt.format(amount * currency.rate);
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  AppLanguage get language => AppLanguage.all.firstWhere((l) => l.code == languageCode, orElse: () => AppLanguage.all.first);

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _prefs.setInt('themeMode', m.index);
    notifyListeners();
  }

  void setLanguage(String code) {
    languageCode = code;
    _prefs.setString('language', code);
    _repo.setLocale(code);
    notifyListeners();
  }

  void setCurrency(Currency c) {
    currency = c;
    _prefs.setString('currency', c.code);
    _repo.setCurrency(c.code);
    _buildFormatter();
    notifyListeners();
  }

  void completeOnboarding() {
    onboardingSeen = true;
    _prefs.setBool('onboardingSeen', true);
    notifyListeners();
  }

  void setPush(bool v) {
    pushNotifications = v;
    _prefs.setBool('push', v);
    notifyListeners();
  }

  void setEmailNotifications(bool v) {
    emailNotifications = v;
    _prefs.setBool('emailNotif', v);
    notifyListeners();
  }

  void addRecentSearch(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    recentSearches
      ..removeWhere((s) => s.toLowerCase() == t.toLowerCase())
      ..insert(0, t);
    if (recentSearches.length > 10) recentSearches = recentSearches.sublist(0, 10);
    _prefs.setStringList('recentSearches', recentSearches);
    notifyListeners();
  }

  void removeRecentSearch(String q) {
    recentSearches.remove(q);
    _prefs.setStringList('recentSearches', recentSearches);
    notifyListeners();
  }

  void clearRecentSearches() {
    recentSearches = [];
    _prefs.remove('recentSearches');
    notifyListeners();
  }
}
