import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// The signed-in customer. The API token lives in the API client; the user is
/// cached so the app opens signed in, then refreshed from `GET /auth/me`.
class AuthProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;

  AuthProvider(this._repo, this._prefs) {
    final raw = _prefs.getString('user');
    if (raw != null && _repo.hasSession) {
      user = User.fromJson(jsonDecode(raw));
    } else {
      _prefs.remove('user');
    }
    // the token was revoked or expired: sign out here too
    _repo.onSessionExpired = () {
      if (user == null) return;
      user = null;
      _save();
    };
  }

  User? user;
  bool get isLoggedIn => user != null;

  void _save() {
    if (user == null) {
      _prefs.remove('user');
    } else {
      _prefs.setString('user', jsonEncode(user!.toJson()));
    }
    notifyListeners();
  }

  /// Refreshes the cached profile; quietly ignored when offline.
  Future<void> refresh() async {
    if (!_repo.hasSession) return;
    try {
      user = await _repo.me();
      _save();
    } on ApiException {
      // offline, or the token expired (handled by onSessionExpired)
    }
  }

  Future<void> login(String email, String password) async {
    user = await _repo.login(email.trim(), password);
    _save();
  }

  Future<void> register({required String name, required String email, required String phone, required String password}) async {
    user = await _repo.register(name: name.trim(), email: email.trim(), phone: phone.trim(), password: password);
    _save();
  }

  /// Sends a sign-in code by SMS; returns the seconds until another may be asked for.
  Future<int> sendOtp(String countryCode, String phone) => _repo.sendOtp(countryCode, phone.trim());

  Future<void> loginWithOtp(String countryCode, String phone, String code) async {
    user = await _repo.verifyOtp(countryCode, phone.trim(), code.trim());
    _save();
  }

  /// False when the customer closed the sign-in page.
  Future<bool> socialLogin(String provider) async {
    final signedIn = await _repo.socialLogin(provider);
    if (signedIn == null) return false;
    user = signedIn;
    _save();
    return true;
  }

  Future<void> updateProfile(User u) async {
    user = await _repo.updateProfile(u);
    _save();
  }

  Future<void> changePassword(String current, String next) => _repo.changePassword(current, next);

  Future<void> logout() async {
    user = null;
    _save();
    try {
      await _repo.setDeviceToken(null); // no more pushes to this phone
    } on ApiException {
      // offline: the next sign-in on this phone takes the token over
    }
    await _repo.logout();
  }
}
