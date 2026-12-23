import 'package:flutter_test/flutter_test.dart';
import 'package:vendora/data/models.dart';

Product _p({Object? quantity, bool inStock = true, bool show = true}) => Product.fromJson({
      'id': 1,
      'name': 'Drill',
      'price': 100,
      'regular_price': 100,
      'in_stock': inStock,
      'quantity': quantity,
      'show_stock': show,
    }, topCategoryOf: (_) => 0);

void main() {
  test('stock shows like the website: the count only when the admin allows it', () {
    expect(_p(quantity: 25).stockLabel(), 'In stock (25 available)');
    expect(_p(quantity: 3).stockLabel(), 'Only 3 left');
    expect(_p(quantity: 3, show: false).stockLabel(), 'In stock');
    expect(_p(quantity: 3, show: false).countShown(), isFalse);
    // "Always Stock In": no count at all
    expect(_p(quantity: null).stockLabel(), 'In stock');
    expect(_p(quantity: null).countShown(), isFalse);
    expect(_p(quantity: 0, inStock: false).stockLabel(), 'Out of stock');
  });
}
