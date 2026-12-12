import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';

class SettingsProvider extends ChangeNotifier {
  final SharedPreferences _prefs;

  SettingsProvider(this._prefs) {
    themeMode = ThemeMode.values[_prefs.getInt('themeMode') ?? 0];
    multiVendor = _prefs.getBool('multiVendor') ?? AppConfig.defaultMultiVendor;
    languageCode = _prefs.getString('language') ?? 'en';
    final code = _prefs.getString('currency') ?? 'USD';
    currency = Currency.all.firstWhere((c) => c.code == code, orElse: () => Currency.all.first);
    onboardingSeen = _prefs.getBool('onboardingSeen') ?? false;
    recentSearches = _prefs.getStringList('recentSearches') ?? [];
    pushNotifications = _prefs.getBool('push') ?? true;
    emailNotifications = _prefs.getBool('emailNotif') ?? true;
    _buildFormatter();
  }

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
    final decimals = currency.rate >= 50 ? 0 : 2;
    _fmt = NumberFormat.currency(symbol: currency.symbol, decimalDigits: decimals);
  }

  String money(double usd) => _fmt.format(usd * currency.rate);

  AppLanguage get language => AppLanguage.all.firstWhere((l) => l.code == languageCode);

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _prefs.setInt('themeMode', m.index);
    notifyListeners();
  }

  void setMultiVendor(bool v) {
    multiVendor = v;
    _prefs.setBool('multiVendor', v);
    notifyListeners();
  }

  void setLanguage(String code) {
    languageCode = code;
    _prefs.setString('language', code);
    notifyListeners();
  }

  void setCurrency(Currency c) {
    currency = c;
    _prefs.setString('currency', c.code);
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
