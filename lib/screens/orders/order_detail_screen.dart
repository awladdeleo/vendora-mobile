import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/auth_provider.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../checkout/payment_screen.dart';
import '../product/product_detail_screen.dart';
import '../support/ticket_create_screen.dart';
import 'invoice_screen.dart';
import 'refund_request_screen.dart';
import 'refund_detail_screen.dart';
import 'refunds_screen.dart';
import 'write_review_screen.dart';
import '../../widgets/app_header.dart';

/// Opens with the order as the list knows it, then loads the full one: only
/// that has the dates of each step and the latest status.
class OrderDetailScreen extends StatefulWidget {
  final Order? order;
  final String code;
  OrderDetailScreen({super.key, required Order this.order}) : code = order.code;

  /// For a link to an order, which may not be in the list.
  const OrderDetailScreen.byCode(this.code, {super.key}) : order = null;
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Order? _order =
      widget.order ??
      context
          .read<OrderProvider>()
          .orders
          .where((o) => o.code == widget.code)
          .firstOrNull;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // a guest's tracked order is already whole, and a checkout split over
    // several stores ("A, B") is not one order on the server
    if (context.read<AuthProvider>().isLoggedIn && !widget.code.contains(',')) {
      _loading = true;
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final orders = context.read<OrderProvider>();
    try {
      final fresh = await orders.open(widget.code);
      if (mounted) setState(() => _order = fresh);
    } on ApiException catch (e) {
      _error = e.message; // shown only when there is nothing else to show
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order != null) return _OrderDetails(order: order, loading: _loading);
    return Scaffold(
      appBar: AppHeader(title: const Text('Order details')),
      body: PullRefresh(
        onRefresh: _refresh,
        child: _loading
            ? const SkeletonList(count: 6, leading: 52)
            : EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Could not open ${widget.code}',
                message: _error ?? 'Sign in to see this order.',
                actionLabel: _error == null ? null : 'Try again',
                onAction: _error == null
                    ? null
                    : () {
                        setState(() {
                          _error = null;
                          _loading = true;
                        });
                        _refresh();
                      },
              ),
      ),
    );
  }
}

class _OrderDetails extends StatelessWidget {
  final Order order;
  final bool loading;
  const _OrderDetails({required this.order, required this.loading});

  Future<void> _buyAgain(BuildContext context) async {
    final catalog = context.read<CatalogProvider>();
    final cart = context.read<CartProvider>();
    await catalog.ensure(order.items.map((i) => i.productId));
    if (!context.mounted) return;
    final cat = catalog.c;
    var added = 0;
    for (final it in order.items) {
      final p = cat.product(it.productId);
      if (p == null || !p.inStock) continue;
      // order lines name their variation ("Red Large"): find it again
      final v = p.variations
          .where((v) => v.name == it.options['Variant'])
          .firstOrNull;
      final options = v?.values ?? p.defaultOptions;
      final stock = p.stockFor(options);
      if (stock > 0 &&
          cart.add(p, qty: it.qty.clamp(1, stock), options: options)) {
        added++;
      }
    }
    context.snack(
      added == 0
          ? 'These items are no longer available'
          : '$added item(s) added to cart',
      error: added == 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    // the provider holds the fresh copy after cancel / payment
    final o =
        context
            .watch<OrderProvider>()
            .orders
            .where((x) => x.code == order.code)
            .firstOrNull ??
        order;
    final c = context.read<CatalogProvider>().c;
    final multi = context.multiVendor;
    final groups = <int, List<OrderItem>>{};
    for (final it in o.items) {
      groups.putIfAbsent(multi ? it.vendorId : 0, () => []).add(it);
    }
    final needsPayment =
        !o.paid && !o.payment.isCod && o.status != OrderStatus.cancelled;

    Widget card(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

    return Scaffold(
      appBar: AppHeader(
        title: const Text('Order details'),
        actions: [
          IconButton(
            tooltip: 'Invoice',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push(InvoiceScreen(order: o)),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      o.status.color,
                      Color.lerp(o.status.color, Colors.black, 0.3)!,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Icon(o.status.icon, color: Colors.white, size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.status.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _statusMessage(o),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            o.code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: o.code));
                            context.snack('Order number copied');
                          },
                        ),
                      ],
                    ),
                    Text(
                      'Placed on ${fmtDateTime(o.date)}',
                      style: context.tt.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    OrderTimeline(o, loading: loading),
                  ],
                ),
              ),
              card(_DeliveryCard(o, loading: loading)),
              for (final e in groups.entries)
                card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (multi && c.vendor(e.key) != null) ...[
                        Row(
                          children: [
                            VendorLogo(c.vendor(e.key)!, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              c.vendor(e.key)!.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                      ] else ...[
                        Text(
                          'Items (${o.itemCount})',
                          style: context.tt.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      for (final it in e.value)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  await context.read<CatalogProvider>().ensure([
                                    it.productId,
                                  ]);
                                  final p = c.product(it.productId);
                                  if (p != null && context.mounted) {
                                    context.push(
                                      ProductDetailScreen(product: p),
                                    );
                                  }
                                },
                                child: AppImage(
                                  it.image,
                                  width: 64 * ImageShapes.product,
                                  height: 64,
                                  radius: 10,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      [
                                        if (it.options.isNotEmpty)
                                          it.options.values.join(' · '),
                                        '${context.money(it.price)} × ${it.qty}',
                                      ].join('  |  '),
                                      style: context.tt.bodySmall,
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (o.status == OrderStatus.delivered &&
                                            !it.reviewed &&
                                            !it.cancelled)
                                          SizedBox(
                                            height: 32,
                                            child: OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 32),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                    ),
                                              ),
                                              onPressed: () => context.push(
                                                WriteReviewScreen(
                                                  order: o,
                                                  item: it,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.star_outline,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Review',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        if (it.cancelled)
                                          const StatusChip(
                                            'Cancelled',
                                            AppColors.danger,
                                            icon: Icons.close,
                                          ),
                                        if (it.cancelled &&
                                            it.cancelReason.isNotEmpty)
                                          Text(
                                            it.cancelReason,
                                            style: context.tt.bodySmall,
                                          ),
                                        if (it.reviewed)
                                          const StatusChip(
                                            'Reviewed',
                                            AppColors.success,
                                            icon: Icons.check,
                                          ),
                                        if (it.refundRequested)
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            // its return request; the list when the number is not known
                                            onTap: () => context.push(
                                              it.refundId.isEmpty
                                                  ? const RefundsScreen()
                                                  : RefundDetailScreen.byId(
                                                      it.refundId,
                                                    ),
                                            ),
                                            child: StatusChip(
                                              it.refundStatus == null
                                                  ? 'Return requested'
                                                  : 'Return ${it.refundStatus!.label.toLowerCase()}',
                                              it.refundStatus?.color ??
                                                  AppColors.warning,
                                              icon: Icons
                                                  .assignment_return_outlined,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                context.money(it.total),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: it.cancelled
                                      ? context.cs.onSurfaceVariant
                                      : null,
                                  decoration: it.cancelled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Delivery address',
                      style: context.tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _Line(Icons.phone_outlined, o.address.contact),
                    _Line(Icons.location_on_outlined, o.address.full),
                    if (o.note.isNotEmpty)
                      _Line(Icons.sticky_note_2_outlined, o.note),
                  ],
                ),
              ),
              card(
                Column(
                  children: [
                    Row(
                      children: [
                        Icon(o.payment.icon, color: o.payment.color),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            o.payment.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        StatusChip(
                          o.paid ? 'Paid' : 'Unpaid',
                          o.paid ? AppColors.success : AppColors.warning,
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    InfoRow('Subtotal', context.money(o.subtotal)),
                    InfoRow(
                      'Shipping',
                      o.shipping == 0 ? 'FREE' : context.money(o.shipping),
                    ),
                    if (o.discount > 0)
                      InfoRow(
                        'Discount${o.couponCode != null ? ' (${o.couponCode})' : ''}',
                        '-${context.money(o.discount)}',
                        valueColor: AppColors.success,
                      ),
                    InfoRow('VAT', context.money(o.tax)),
                    if (o.cancelledTotal > 0)
                      InfoRow(
                        'Cancelled items',
                        '-${context.money(o.cancelledTotal)}',
                      ),
                    const Divider(height: 20),
                    InfoRow('Total', context.money(o.total), bold: true),
                  ],
                ),
              ),
              // the main thing to do again, then the rest as equal tiles
              FilledButton.icon(
                onPressed: () => _buyAgain(context),
                icon: const Icon(Icons.replay),
                label: const Text('Buy again'),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, a) in [
                      _Action(
                        Icons.receipt_long_outlined,
                        'Invoice',
                        () => context.push(InvoiceScreen(order: o)),
                      ),
                      _Action(
                        Icons.support_agent,
                        'Get help',
                        () => context.push(
                          TicketCreateScreen(
                            initialCategory: 'Order',
                            orderCode: o.code,
                            initialSubject: 'Help with order ${o.code}',
                          ),
                        ),
                      ),
                      if (o.canRefund)
                        _Action(
                          Icons.assignment_return_outlined,
                          'Return',
                          () => context.push(RefundRequestScreen(order: o)),
                        ),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: a),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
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
    OrderStatus.pending =>
      o.paid || o.payment.isCod
          ? 'Waiting for the seller to confirm your order.'
          : 'Waiting for payment.',
    OrderStatus.confirmed => 'Your order is confirmed and being prepared.',
    OrderStatus.readyToShip => 'Packed and waiting for courier pickup.',
    OrderStatus.shipped =>
      'On the way! Expected within ${o.shippingMethod.eta}.',
    OrderStatus.delivered => 'Delivered. Enjoy your purchase!',
    OrderStatus.cancelled => 'This order was cancelled.',
    OrderStatus.returned => 'Items were returned to the seller.',
  };
}

/// An order action: its icon over its name.
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Action(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    final tint = context.cs.primary;
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          color: context.cs.surface,
          borderRadius: BorderRadius.circular(4),
          boxShadow: softShadow(context),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(icon, size: 20, color: tint),
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who brings the order, how to reach them, and where the parcel has been.
class _DeliveryCard extends StatelessWidget {
  final Order o;
  final bool loading;
  const _DeliveryCard(this.o, {required this.loading});

  static Color _color(String status) => switch (status) {
    'Delivered' => AppColors.success,
    'Returned' || 'Cancelled' => AppColors.danger,
    'Pending' => AppColors.warning,
    _ => AppColors.info,
  };

  Future<void> _launch(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) {
      context.snack('Could not open ${uri.path}', error: true);
    }
  }

  Widget _call(BuildContext context, String phone) => TextButton.icon(
    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
    onPressed: () => _launch(context, Uri(scheme: 'tel', path: phone)),
    icon: const Icon(Icons.call_outlined, size: 16),
    label: const Text('Call'),
  );

  @override
  Widget build(BuildContext context) {
    final d = o.delivery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Delivery details',
                style: context.tt.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (d != null && d.status.isNotEmpty)
              StatusChip(Delivery.label(d.status), _color(d.status)),
          ],
        ),
        const SizedBox(height: 10),
        if (d == null && loading)
          const Shimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 220, height: 14),
                SizedBox(height: 12),
                SkeletonBox(width: 160, height: 14),
                SizedBox(height: 12),
                SkeletonBox(width: 190, height: 14),
              ],
            ),
          )
        else if (d == null)
          _Line(
            Icons.inventory_2_outlined,
            o.status.isTerminal || o.status == OrderStatus.delivered
                ? 'There are no delivery details for this order.'
                : 'The shop is preparing your order. The delivery person and tracking show here once it is handed over.',
          )
        else ...[
          if (d.status == 'Cancelled')
            const _Line(
              Icons.error_outline,
              'This shipment was cancelled. The seller can send it again.',
            )
          else if (d.status == 'Returned')
            const _Line(
              Icons.error_outline,
              'This shipment went back to the seller.',
            ),
          if (d.partner.isNotEmpty)
            _Fact(
              Icons.local_shipping_outlined,
              'Delivered by',
              d.partner,
              action: d.partnerPhone.isEmpty
                  ? null
                  : _call(context, d.partnerPhone),
            ),
          if (d.person.isNotEmpty)
            _Fact(
              Icons.person_outline,
              'Delivery person',
              [d.person, d.personPhone].where((s) => s.isNotEmpty).join(' · '),
              action: d.personPhone.isEmpty
                  ? null
                  : _call(context, d.personPhone),
            ),
          if (d.status == 'Delivered' && d.delivered != null)
            _Fact(
              Icons.event_available_outlined,
              'Delivered on',
              fmtDateTime(d.delivered!),
            )
          else if (!d.stopped && d.expected != null)
            _Fact(Icons.event_outlined, 'Expected by', fmtDate(d.expected!)),
          if (d.number.isNotEmpty)
            _Fact(Icons.tag, 'Shipment number', d.number),
          if (d.trackingId.isNotEmpty || d.trackingLink.isNotEmpty)
            _Fact(
              Icons.qr_code_2,
              'Tracking ID',
              d.trackingId.isEmpty ? 'Follow it online' : d.trackingId,
              action: d.trackingLink.isNotEmpty
                  ? TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () =>
                          _launch(context, Uri.parse(d.trackingLink)),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Track'),
                    )
                  : IconButton(
                      tooltip: 'Copy',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy, size: 16),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: d.trackingId));
                        context.snack('Tracking ID copied');
                      },
                    ),
            ),
          if (d.updates.isNotEmpty) ...[
            const Divider(height: 24),
            const Text(
              'Shipment updates',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final (i, u) in d.updates.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: i == 0 ? _color(u.status) : context.cs.outline,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        Delivery.label(u.status),
                        style: TextStyle(
                          fontWeight: i == 0
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(fmtDateTime(u.date), style: context.tt.bodySmall),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }
}

/// A labelled fact with something to do about it at the end.
class _Fact extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? action;
  const _Fact(this.icon, this.label, this.value, {this.action});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, size: 20, color: context.cs.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.tt.bodySmall),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        ?action,
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Line(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.cs.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// How far the order is: ticked steps are done, the current one is marked,
/// the grey ones are still to come.
class OrderTimeline extends StatelessWidget {
  final Order o;

  /// The dates of the steps are on their way.
  final bool loading;
  const OrderTimeline(this.o, {super.key, this.loading = false});

  static String _title(OrderStatus s) => switch (s) {
    OrderStatus.pending => 'Order placed',
    OrderStatus.confirmed => 'Confirmed',
    OrderStatus.readyToShip => 'Ready to ship',
    _ => s.label,
  };

  static String _about(OrderStatus s) => switch (s) {
    OrderStatus.pending => 'We received your order',
    OrderStatus.confirmed => 'The seller accepted your order',
    OrderStatus.readyToShip => 'Packed and waiting for the courier',
    OrderStatus.shipped => 'On the way to your address',
    OrderStatus.delivered => 'The package was handed over',
    OrderStatus.cancelled => 'This order was cancelled',
    OrderStatus.returned => 'The package went back to the seller',
  };

  @override
  Widget build(BuildContext context) {
    final steps = o.steps;
    final grey = context.cs.outline;
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      _Dot(step),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: !steps[i + 1].reached
                                ? grey
                                : steps[i + 1].status.isTerminal
                                ? steps[i + 1].status.color
                                : AppColors.success,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 3,
                      bottom: i < steps.length - 1 ? 18 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _title(step.status),
                                style: TextStyle(
                                  fontWeight: step.reached
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: step.reached
                                      ? null
                                      : context.cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (step.current &&
                                !step.status.isTerminal &&
                                step.status != OrderStatus.delivered) ...[
                              const SizedBox(width: 8),
                              StatusChip('Now', step.status.color),
                            ],
                          ],
                        ),
                        if (step.reached) ...[
                          const SizedBox(height: 2),
                          Text(
                            _about(step.status),
                            style: context.tt.bodySmall,
                          ),
                          if (step.date != null)
                            Text(
                              fmtDateTime(step.date!),
                              style: context.tt.bodySmall?.copyWith(
                                fontSize: 11,
                              ),
                            )
                          else if (loading)
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Shimmer(
                                child: SkeletonBox(width: 120, height: 10),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final OrderStep step;
  const _Dot(this.step);
  @override
  Widget build(BuildContext context) {
    final done =
        step.reached && (!step.current || step.status == OrderStatus.delivered);
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppColors.success
            : step.reached
            ? step.status.color
            : null,
        border: step.reached
            ? null
            : Border.all(color: context.cs.outline, width: 2),
      ),
      child: step.reached
          ? Icon(
              done ? Icons.check : step.status.icon,
              size: 16,
              color: Colors.white,
            )
          : null,
    );
  }
}
