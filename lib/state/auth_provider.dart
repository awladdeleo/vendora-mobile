import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/repository.dart';

class AuthProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;

  AuthProvider(this._repo, this._prefs) {
    final raw = _prefs.getString('user');
    if (raw != null) user = User.fromJson(jsonDecode(raw));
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

  Future<void> login(String email, String password) async {
    user = await _repo.login(email.trim(), password);
    _save();
  }

  Future<void> register({required String name, required String email, required String phone, required String password}) async {
    user = await _repo.register(name: name.trim(), email: email.trim(), phone: phone.trim(), password: password);
    _save();
  }

  Future<void> socialLogin(String provider) async {
    user = await _repo.socialLogin(provider);
    _save();
  }

  Future<void> updateProfile(User u) async {
    user = await _repo.updateProfile(u);
    _save();
  }

  Future<void> changePassword(String current, String next) => _repo.changePassword(current, next);

  void logout() {
    user = null;
    _save();
  }
}
