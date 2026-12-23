import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/data/models.dart';

import 'fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('a review sends the product, seller and delivery parts like the website', () async {
    final fake = await FakeApi.create();
    final item = OrderItem(key: 'ITEM1', productId: 1, name: 'Shirt', image: '', price: 10, qty: 1, options: const {}, vendorId: 2);
    final order = Order.fromJson(fixture('account')['order'] as Map<String, dynamic>);
    await fake.repo.submitReview(
      order: order,
      item: item,
      review: ReviewDraft(
        productRating: 4,
        productText: ' Nice fabric ',
        photos: [Uint8List.fromList([1, 2, 3])],
        seller: SellerMood.neutral,
        sellerText: 'Slow replies',
        deliveryRating: 2,
        anonymous: true,
      ),
    );
    final r = fake.requests.last;
    expect(r.url.path, '/api/v1/order-items/ITEM1/review');
    expect(r.headers['content-type'], startsWith('multipart/form-data'));
    final body = r.body;
    for (final (k, v) in [
      ('product_rating', '4'),
      ('product_review_type', 'Satisfactory'),
      ('product_review', 'Nice fabric'),
      ('seller_review_type', 'Neutral'),
      ('seller_review', 'Slow replies'),
      ('delivery_rating', '2'),
      ('delivery_review_type', 'Poor'),
      ('anonymous', '1'),
    ]) {
      expect(body, contains('name="$k"\r\n\r\n$v\r\n'), reason: k);
    }
    expect(body, contains('name="images[]"; filename="photo_1.jpg"'));
    expect(body, isNot(contains('delivery_review"')));
    expect(item.reviewed, isTrue);
  });

  test('a single-vendor shop sends no seller part', () {
    final api = const ReviewDraft(sellerText: 'ignored').toApi();
    expect(api.keys, isNot(contains('seller_review_type')));
    expect(api.keys, isNot(contains('seller_review')));
    expect(api['product_rating'], '5');
    expect(api['delivery_review_type'], 'Delightful');
  });

  test('a return request sends its photos', () async {
    final fake = await FakeApi.create();
    final item = OrderItem(key: 'ITEM2', productId: 1, name: 'Shirt', image: '', price: 10, qty: 1, options: const {}, vendorId: 2);
    final order = Order.fromJson(fixture('account')['order'] as Map<String, dynamic>);
    try {
      await fake.repo.requestRefund(order: order, items: [item], reason: 'Item damaged', details: 'Torn sleeve', photos: [Uint8List.fromList([9, 9])]);
    } catch (_) {} // the fake server may not answer refunds: only the request matters here
    final r = fake.requests.last;
    expect(r.url.path, '/api/v1/order-items/ITEM2/refund');
    expect(r.body, contains('name="reason"\r\n\r\nItem damaged\nTorn sleeve\r\n'));
    expect(r.body, contains('name="images[]"; filename="photo_1.jpg"'));
  });
}
