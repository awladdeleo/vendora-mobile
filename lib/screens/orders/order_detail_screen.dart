import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../checkout/payment_screen.dart';
import '../product/product_detail_screen.dart';
import '../support/ticket_create_screen.dart';
import 'invoice_screen.dart';
import 'refund_request_screen.dart';
import 'write_review_screen.dart';

class OrderDetailScreen extends StatelessWidget {
  final Order order;
  const OrderDetailScreen({super.key, required this.order});

  Future<void> _cancel(BuildContext context) async {
    const reasons = ['Changed my mind', 'Found a better price', 'Ordered by mistake', 'Delivery is too slow', 'Other'];
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Why are you cancelling?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 8),
          for (final r in reasons) ListTile(title: Text(r), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(ctx, r)),
        ]),
      ),
    );
    if (reason == null || !context.mounted) return;
    try {
      await context.read<OrderProvider>().cancel(order, reason);
      if (context.mounted) context.snack('Order cancelled');
    } catch (e) {
      if (context.mounted) context.snack(e.toString(), error: true);
    }
  }

  void _buyAgain(BuildContext context) {
    final cat = context.read<CatalogProvider>().c;
    final cart = context.read<CartProvider>();
    var added = 0;
    for (final it in order.items) {
      final p = cat.product(it.productId);
      if (p == null || !p.inStock) continue;
      // order lines name their variation ("Red Large"): find it again
      final v = p.variations.where((v) => v.name == it.options['Variant']).firstOrNull;
      final options = v?.values ?? p.defaultOptions;
      final stock = p.stockFor(options);
      if (stock > 0 && cart.add(p, qty: it.qty.clamp(1, stock), options: options)) added++;
    }
    context.snack(added == 0 ? 'These items are no longer available' : '$added item(s) added to cart', error: added == 0);
  }

  @override
  Widget build(BuildContext context) {
    // the provider holds the fresh copy after cancel / payment
    final o = context.watch<OrderProvider>().orders.where((x) => x.code == order.code).firstOrNull ?? order;
    final c = context.read<CatalogProvider>().c;
    final multi = context.multiVendor;
    final groups = <int, List<OrderItem>>{};
    for (final it in o.items) {
      groups.putIfAbsent(multi ? it.vendorId : 0, () => []).add(it);
    }
    final needsPayment = !o.paid && !o.payment.isCod && o.status != OrderStatus.cancelled;

    Widget card(Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(child: Padding(padding: const EdgeInsets.all(16), child: child)),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order details'),
        actions: [
          IconButton(tooltip: 'Invoice', icon: const Icon(Icons.receipt_long_outlined), onPressed: () => context.push(InvoiceScreen(order: o))),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [o.status.color, Color.lerp(o.status.color, Colors.black, 0.3)!]),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Row(children: [
                Icon(o.status.icon, color: Colors.white, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.status.label, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text(_statusMessage(o), style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
                  ]),
                ),
              ]),
            ),
            card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(o.code, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: o.code));
                    context.snack('Order number copied');
                  },
                ),
              ]),
              Text('Placed on ${fmtDateTime(o.date)}', style: context.tt.bodySmall),
              if (o.trackingNumber != null) ...[
                const SizedBox(height: 6),
                Text('Tracking: ${o.trackingNumber}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 16),
              OrderTimeline(o),
            ])),
            for (final e in groups.entries)
              card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (multi && c.vendor(e.key) != null) ...[
                  Row(children: [
                    VendorLogo(c.vendor(e.key)!, size: 24),
                    const SizedBox(width: 8),
                    Text(c.vendor(e.key)!.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  const Divider(height: 20),
                ] else ...[
                  Text('Items', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                ],
                for (final it in e.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      GestureDetector(
                        onTap: () {
                          final p = c.product(it.productId);
                          if (p != null) context.push(ProductDetailScreen(product: p));
                        },
                        child: AppImage(it.image, width: 64, height: 64, radius: 10, fit: BoxFit.contain, padding: const EdgeInsets.all(3)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text([if (it.options.isNotEmpty) it.options.values.join(' · '), '${context.money(it.price)} × ${it.qty}'].join('  |  '),
                              style: context.tt.bodySmall),
                          const SizedBox(height: 6),
                          Wrap(spacing: 8, runSpacing: 6, children: [
                            if (o.status == OrderStatus.delivered && !it.reviewed)
                              SizedBox(
                                height: 32,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 10)),
                                  onPressed: () => context.push(WriteReviewScreen(order: o, item: it)),
                                  icon: const Icon(Icons.star_outline, size: 16),
                                  label: const Text('Review', style: TextStyle(fontSize: 12)),
                                ),
                              ),
                            if (it.reviewed) const StatusChip('Reviewed', AppColors.success, icon: Icons.check),
                            if (it.refundRequested) const StatusChip('Refund requested', AppColors.warning, icon: Icons.assignment_return_outlined),
                          ]),
                        ]),
                      ),
                      Text(context.money(it.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ])),
            card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Delivery', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _Line(Icons.person_outline, '${o.address.name} · ${o.address.phone}'),
              _Line(Icons.location_on_outlined, o.address.full),
              _Line(o.shippingMethod.icon, '${o.shippingMethod.name} (${o.shippingMethod.eta})'),
              if (o.note.isNotEmpty) _Line(Icons.sticky_note_2_outlined, o.note),
            ])),
            card(Column(children: [
              Row(children: [
                Icon(o.payment.icon, color: o.payment.color),
                const SizedBox(width: 10),
                Expanded(child: Text(o.payment.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                StatusChip(o.paid ? 'Paid' : 'Unpaid', o.paid ? AppColors.success : AppColors.warning),
              ]),
              const Divider(height: 24),
              InfoRow('Subtotal', context.money(o.subtotal)),
              InfoRow('Shipping', o.shipping == 0 ? 'FREE' : context.money(o.shipping)),
              if (o.discount > 0) InfoRow('Discount${o.couponCode != null ? ' (${o.couponCode})' : ''}', '-${context.money(o.discount)}', valueColor: AppColors.success),
              InfoRow('VAT', context.money(o.tax)),
              const Divider(height: 20),
              InfoRow('Total', context.money(o.total), bold: true),
            ])),
            Wrap(spacing: 10, runSpacing: 10, children: [
              if (o.canCancel)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: () async {
                    if (await confirmDialog(context, title: 'Cancel order?', message: 'This cannot be undone.', confirm: 'Yes, cancel', destructive: true) &&
                        context.mounted) {
                      _cancel(context);
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel order'),
                ),
              if (o.canRefund)
                OutlinedButton.icon(
                  onPressed: () => context.push(RefundRequestScreen(order: o)),
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: const Text('Return / Refund'),
                ),
              OutlinedButton.icon(onPressed: () => _buyAgain(context), icon: const Icon(Icons.replay), label: const Text('Buy again')),
              OutlinedButton.icon(
                onPressed: () => context.push(InvoiceScreen(order: o)),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Invoice'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push(TicketCreateScreen(initialCategory: 'Order', orderCode: o.code, initialSubject: 'Help with order ${o.code}')),
                icon: const Icon(Icons.support_agent),
                label: const Text('Get help'),
              ),
            ]),
            const SizedBox(height: 24),
          ]),
        ),
      ),
      bottomNavigationBar: needsPayment
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: () => context.push(PaymentScreen(order: o)),
                  icon: const Icon(Icons.lock_outline),
                  label: Text('Pay now ${context.money(o.total)}'),
                ),
              ),
            )
          : null,
    );
  }

  String _statusMessage(Order o) => switch (o.status) {
        OrderStatus.pending => o.paid || o.payment.isCod ? 'Waiting for the seller to confirm your order.' : 'Waiting for payment.',
        OrderStatus.confirmed => 'Your order is confirmed and being prepared.',
        OrderStatus.readyToShip => 'Packed and waiting for courier pickup.',
        OrderStatus.shipped => 'On the way! Expected within ${o.shippingMethod.eta}.',
        OrderStatus.delivered => 'Delivered. Enjoy your purchase!',
        OrderStatus.cancelled => 'This order was cancelled.',
        OrderStatus.returned => 'Items were returned to the seller.',
      };
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Line(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: context.cs.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );
}

/// Vertical status timeline built from the order history.
class OrderTimeline extends StatelessWidget {
  final Order o;
  const OrderTimeline(this.o, {super.key});
  @override
  Widget build(BuildContext context) {
    final steps = <(OrderStatus, OrderHistory?)>[];
    if (o.status.isTerminal) {
      for (final h in o.history) {
        steps.add((h.status, h));
      }
    } else {
      for (final s in OrderStatus.flow) {
        steps.add((s, o.history.where((h) => h.status == s).lastOrNull));
      }
    }
    return Column(children: [
      for (final (i, (s, h)) in steps.indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 28,
              child: Column(children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: h != null ? s.color : context.cs.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(h != null ? s.icon : Icons.circle, size: h != null ? 14 : 8, color: h != null ? Colors.white : context.cs.outline),
                ),
                if (i < steps.length - 1)
                  Expanded(
                    child: Container(width: 2, color: steps[i + 1].$2 != null ? s.color : context.cs.outline),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.label, style: TextStyle(fontWeight: FontWeight.w700, color: h == null ? context.cs.onSurfaceVariant : null)),
                  if (h != null) ...[
                    Text(h.note, style: context.tt.bodySmall),
                    Text(fmtDateTime(h.date), style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                  ],
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}
