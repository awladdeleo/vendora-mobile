import 'package:flutter_test/flutter_test.dart';
import 'package:vendora/data/models.dart';

/// The wording the server really writes (OrderWorkflow / OrderHistoryService).
const _all = [
  ('Processing', 'Thank you for shopping at Vendora! Your order is pending.', '2026-12-13T20:34:54Z'),
  ('Payment Pending', 'Payment is Pending (Total amount is 2486)', '2026-12-13T20:34:54Z'),
  ('Processing', 'Order item ITM-0000122 has been confirmed', '2026-12-14T17:20:31Z'),
  ('Processing', 'Your package is ready to ship', '2026-12-14T17:20:34Z'),
  ('Shipped', 'Your package is on the way', '2026-12-14T17:25:00Z'),
  ('Payment Confirm', 'Payment has been paid (Cash collected on delivery)', '2026-12-14T17:29:58Z'),
  ('Delivered', 'Your package has been delivered', '2026-12-14T17:29:58Z'),
];

Order _order(String status, List<(String, String, String)> history, {String? deliveredAt}) => Order.fromJson({
  'key': '#E1',
  'status': status,
  'date': '2026-12-13T20:34:54Z',
  'delivered_at': deliveredAt,
  'history': [for (final (a, d, t) in history) {'action': a, 'description': d, 'date': t}],
});

void main() {
  test('a delivered order has every step, each with its own date', () {
    final steps = _order('Delivered', _all).steps;
    expect(steps.map((s) => s.status), OrderStatus.flow);
    expect(steps.every((s) => s.reached), isTrue);
    expect(steps.map((s) => s.date!.toUtc().toIso8601String().substring(0, 19)), [
      '2026-12-13T20:34:54',
      '2026-12-14T17:20:31',
      '2026-12-14T17:20:34',
      '2026-12-14T17:25:00',
      '2026-12-14T17:29:58',
    ]);
  });

  test('without a history the status still decides which steps are done', () {
    final steps = _order('Delivered', [], deliveredAt: '2026-12-14T17:29:58Z').steps;
    expect(steps.every((s) => s.reached), isTrue);
    expect(steps.last.date, isNotNull);
    expect(steps[1].date, isNull);
  });

  test('a pending payment does not confirm the order', () {
    final steps = _order('Pending', _all.take(2).toList()).steps;
    expect(steps.map((s) => s.reached), [true, false, false, false, false]);
    expect(steps.first.current, isTrue);
  });

  test('a called-off shipment goes back to confirmed', () {
    final steps = _order('Confirm', [
      ..._all.take(5),
      ('Processing', 'Shipment cancelled, the order is waiting to be shipped again', '2026-12-15T10:00:00Z'),
    ]).steps;
    expect(steps.map((s) => s.reached), [true, true, false, false, false]);
  });

  test('cancelled and returned orders end at that step', () {
    final cancelled = _order('Cancelled', [
      ..._all.take(2),
      ('Cancellation in Process', 'Order has been cancelled (by customer)', '2026-12-14T10:00:00Z'),
    ]).steps;
    expect(cancelled.map((s) => s.status), [OrderStatus.pending, OrderStatus.cancelled]);
    expect(cancelled.last.date, isNotNull);

    final returned = _order('Returned', [
      ..._all.take(5),
      ('Cancellation in Process', 'The package was returned to the seller', '2026-12-16T10:00:00Z'),
    ]).steps;
    expect(returned.last.status, OrderStatus.returned);
    expect(returned.last.date, isNotNull);
    expect(returned, hasLength(5));
  });

  test('a cancelled item of a delivered order is not counted, reviewed or returned', () {
    final o = Order.fromJson({
      'key': '#E2',
      'status': 'Delivered',
      'date': '2026-12-13T20:34:54Z',
      'totals': {'items': 300, 'total': 200, 'cancelled': 100},
      'items': [
        {'key': 'A', 'quantity': 2, 'price': 100, 'status': 'Delivered', 'can_review': true, 'can_refund': true},
        {'key': 'B', 'quantity': 1, 'price': 100, 'status': 'Cancelled', 'can_review': false, 'can_refund': false},
      ],
    });
    expect(o.itemCount, 2);
    expect(o.items.last.cancelled, isTrue);
    expect(o.total, 200);
    expect(o.cancelledTotal, 100);
  });

  test('an older server: the app takes the cancelled items off the total itself', () {
    final o = Order.fromJson({
      'key': '#E3',
      'status': 'Delivered',
      'totals': {'items': 300, 'total': 330},
      'items': [
        {'key': 'A', 'quantity': 1, 'price': 200, 'total': 220, 'status': 'Delivered', 'can_review': true},
        {'key': 'B', 'quantity': 1, 'price': 100, 'total': 110, 'status': 'Cancelled', 'cancel_reason': 'stock out', 'can_review': true},
      ],
    });
    expect(o.total, 220);
    expect(o.cancelledTotal, 110);
    expect(o.items.last.canReviewItem, isFalse);
    expect(o.items.last.cancelReason, 'stock out');
  });
}
