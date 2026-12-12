import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';

/// Wishlist + product compare list (both persisted locally).
class WishlistProvider extends ChangeNotifier {
  final SharedPreferences _prefs;
  WishlistProvider(this._prefs)
      : ids = (_prefs.getStringList('wishlist') ?? []).map(int.parse).toList(),
        compareIds = (_prefs.getStringList('compare') ?? []).map(int.parse).toList();

  final List<int> ids;
  final List<int> compareIds;

  bool contains(int id) => ids.contains(id);
  bool inCompare(int id) => compareIds.contains(id);
  int get count => ids.length;

  /// Returns true if the product is now in the wishlist.
  bool toggle(int id) {
    final added = !ids.contains(id);
    added ? ids.insert(0, id) : ids.remove(id);
    _prefs.setStringList('wishlist', ids.map((e) => '$e').toList());
    notifyListeners();
    return added;
  }

  void clear() {
    ids.clear();
    _prefs.remove('wishlist');
    notifyListeners();
  }

  /// Returns null on success, or an error message.
  String? toggleCompare(int id) {
    if (compareIds.contains(id)) {
      compareIds.remove(id);
    } else {
      if (compareIds.length >= AppConfig.maxCompare) return 'You can compare up to ${AppConfig.maxCompare} products';
      compareIds.add(id);
    }
    _prefs.setStringList('compare', compareIds.map((e) => '$e').toList());
    notifyListeners();
    return null;
  }

  void clearCompare() {
    compareIds.clear();
    _prefs.remove('compare');
    notifyListeners();
  }
}
