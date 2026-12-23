import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// A product list read from the server as it is scrolled.
class ProductFeed extends ChangeNotifier {
  final Future<ProductPage> Function(int page) _fetch;
  ProductFeed(this._fetch) {
    loadMore();
  }

  final List<Product> items = [];
  final Set<int> _ids = {};
  int total = 0;
  int _page = 0;
  bool _last = false;
  bool _loading = false;
  bool _disposed = false;
  String? error;

  bool get hasMore => !_last;
  bool get firstLoad => _page == 0 && error == null;

  Future<void> loadMore() async {
    if (_loading || _last || error != null) return;
    _loading = true;
    try {
      final res = await _fetch(_page + 1);
      if (_disposed) return;
      _page++;
      total = res.total;
      _last = _page >= res.lastPage || res.items.isEmpty;
      // the store may change between two pages: never show a product twice
      items.addAll(res.items.where((p) => _ids.add(p.id)));
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not load the products.';
    } finally {
      _loading = false;
    }
    if (!_disposed) notifyListeners();
  }

  void retry() {
    error = null;
    notifyListeners();
    loadMore();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
