import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/account_provider.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../account/address_form_screen.dart';
import 'coupon_sheet.dart';
import 'order_success_screen.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Address? _address;
  PaymentMethod _payment = PaymentMethod.all.first;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final account = context.read<AccountProvider>();
    account.load().then((_) {
      if (mounted) setState(() => _address ??= account.defaultAddress);
    });
    _address = account.defaultAddress;
    // the server prices the cart: delivery, tax, coupon and allowed payment methods
    WidgetsBinding.instance.addPostFrameCallback((_) => _quote());
  }

  Future<void> _quote() async {
    final q = await context.read<CartProvider>().refreshQuote();
    if (!mounted || q == null) return;
    final methods = _methods(q);
    if (methods.isNotEmpty && !methods.contains(_payment)) setState(() => _payment = methods.first);
    if (q.couponError != null) context.snack(q.couponError!, error: true);
  }

  /// What the server allows for this cart: cash on delivery only when every
  /// item allows it. Before the quote arrives, the store's list.
  List<PaymentMethod> _methods(CartQuote? q) => q != null ? q.paymentMethods : PaymentMethod.all;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickAddress() async {
    final a = await showModalBottomSheet<Address>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddressPicker(selected: _address),
    );
    if (a != null) setState(() => _address = a);
  }

  Future<void> _placeOrder() async {
    final cart = context.read<CartProvider>();
    final orders = context.read<OrderProvider>();
    final account = context.read<AccountProvider>();
    if (_address == null) {
      context.snack('Please add a delivery address', error: true);
      return;
    }
    final items = cart.selected;
    try {
      final order = await orders.place(OrderDraft(
        items: items,
        address: _address!,
        payment: _payment,
        couponCode: cart.coupon?.code,
        note: _note.text.trim(),
      ));
      cart.removePurchased(items);
      account.refreshNotifications();
      if (!mounted) return;
      if (_payment.isCod || order.paymentUrl == null) {
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order)), (r) => r.isFirst);
      } else {
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => PaymentScreen(order: order)), (r) => r.isFirst);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      context.snack(e.message, error: true);
      // prices, stock or the coupon changed since the quote
      if (e.status == 422) _quote();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final multi = context.multiVendor;
    final c = context.read<CatalogProvider>().c;
    final groups = cart.groups(multiVendor: multi, onlySelected: true);
    final t = cart.totals(multiVendor: multi);
    final methods = _methods(cart.quote);
    final account = context.watch<AccountProvider>();
    if (_address != null && !account.addresses.any((a) => a.id == _address!.id) && account.addresses.isNotEmpty) {
      _address = account.defaultAddress;
    }

    if (cart.selected.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const EmptyState(icon: Icons.shopping_cart_outlined, title: 'Nothing to check out', message: 'Select items in your cart first.'),
      );
    }

    Widget section(String title, Widget child, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(title, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  ?trailing,
                ]),
                const SizedBox(height: 12),
                child,
              ]),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _Steps(current: 1),
            const SizedBox(height: 16),
            section(
              'Delivery address',
              _address == null
                  ? OutlinedButton.icon(
                      onPressed: () async {
                        final a = await context.push<Address>(const AddressFormScreen());
                        if (a != null) setState(() => _address = a);
                      },
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Add delivery address'),
                    )
                  : _AddressView(_address!),
              trailing: _address == null ? null : TextButton(onPressed: _pickAddress, child: const Text('Change')),
            ),
            for (final (i, e) in groups.entries.indexed)
              section(
                multi ? 'Shipment ${i + 1} of ${groups.length}' : 'Items (${e.value.length})',
                Column(children: [
                  if (multi && c.vendor(e.key) != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        VendorLogo(c.vendor(e.key)!, size: 24),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.vendor(e.key)!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                    ),
                  for (final item in e.value)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        AppImage(item.product.thumbnail, width: 54, height: 54, radius: 10, fit: BoxFit.contain),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(item.product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text([if (item.options.isNotEmpty) item.optionsLabel, 'Qty ${item.qty}'].join(' · '), style: context.tt.bodySmall),
                          ]),
                        ),
                        Text(context.money(item.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                ]),
              ),
            section(
              'Payment method',
              RadioGroup<PaymentMethod>(
                groupValue: _payment,
                onChanged: (v) => setState(() => _payment = v!),
                child: Column(children: [
                  if (methods.isEmpty)
                    const Text('No payment method is available for these items. Some of them can\'t be paid on delivery and online payment is not enabled. Remove them or contact the store.',
                        style: TextStyle(color: AppColors.danger)),
                  for (final m in methods)
                    _ChoiceTile(
                      selected: _payment == m,
                      onTap: () => setState(() => _payment = m),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: m.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(2)),
                        child: m.logo.isEmpty ? Icon(m.icon, color: m.color) : AppImage(m.logo, width: 40, height: 40, fit: BoxFit.contain, padding: const EdgeInsets.all(4)),
                      ),
                      title: m.name,
                      subtitle: m.description,
                      radio: Radio<PaymentMethod>(value: m),
                    ),
                ]),
              ),
            ),
            section(
              'Coupon',
              cart.coupon == null
                  ? OutlinedButton.icon(
                      onPressed: () => showCouponSheet(context),
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: const Text('Apply coupon'),
                    )
                  : Row(children: [
                      const Icon(Icons.check_circle, color: AppColors.success),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${cart.coupon!.code} · ${cart.coupon!.title}', style: const TextStyle(fontWeight: FontWeight.w600))),
                      TextButton(onPressed: cart.removeCoupon, child: const Text('Remove')),
                    ]),
            ),
            section(
              'Order note',
              TextField(
                controller: _note,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Delivery instructions, gift message… (optional)'),
              ),
            ),
            section(
              'Order summary',
              Column(children: [
                if (cart.quote != null)
                  for (final problem in cart.quote!.problems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                        const SizedBox(width: 8),
                        Expanded(child: Text(problem, style: const TextStyle(color: AppColors.danger, fontSize: 13))),
                      ]),
                    ),
                if (cart.quoteError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Expanded(child: Text(cart.quoteError!, style: const TextStyle(color: AppColors.danger, fontSize: 13))),
                      TextButton(onPressed: _quote, child: const Text('Retry')),
                    ]),
                  ),
                InfoRow('Subtotal', context.money(t.subtotal)),
                InfoRow(multi && t.shipments > 1 ? 'Shipping (${t.shipments} shipments)' : 'Shipping',
                    t.shipping == 0 ? 'FREE' : context.money(t.shipping), valueColor: t.shipping == 0 ? AppColors.success : null),
                if (t.discount > 0) InfoRow('Discount', '-${context.money(t.discount)}', valueColor: AppColors.success),
                if (t.tax > 0) InfoRow('Tax', context.money(t.tax)),
                const Divider(height: 20),
                InfoRow('Total', context.money(t.total), bold: true),
                if (cart.quoting) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator(minHeight: 2)),
              ]),
            ),
            Row(children: [
              const Icon(Icons.lock_outline, size: 16, color: AppColors.success),
              const SizedBox(width: 6),
              Expanded(child: Text('Payments are secured with 256-bit SSL encryption.', style: context.tt.bodySmall)),
            ]),
            const SizedBox(height: 16),
          ]),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: context.cs.surface, border: Border(top: BorderSide(color: context.cs.outline))),
          child: Row(children: [
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Total', style: context.tt.bodySmall),
                FittedBox(fit: BoxFit.scaleDown, child: Text(context.money(t.total), style: context.tt.titleLarge?.copyWith(color: context.cs.primary))),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: AsyncButton(
                label: _payment.isCod ? 'Place order' : 'Pay ${context.money(t.total)}',
                icon: Icons.lock_outline,
                onPressed: cart.quoting || methods.isEmpty || !methods.contains(_payment) ? null : _placeOrder,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  final int current;
  const _Steps({required this.current});
  @override
  Widget build(BuildContext context) {
    const labels = ['Cart', 'Checkout', 'Payment', 'Done'];
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        Column(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: i <= current ? context.cs.primary : context.cs.outline,
            child: i < current
                ? const Icon(Icons.check, size: 15, color: Colors.white)
                : Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          Text(labels[i], style: TextStyle(fontSize: 11, fontWeight: i == current ? FontWeight.w800 : FontWeight.w500)),
        ]),
        if (i < labels.length - 1)
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.only(bottom: 16, left: 4, right: 4),
              color: i < current ? context.cs.primary : context.cs.outline,
            ),
          ),
      ],
    ]);
  }
}

class _ChoiceTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget radio;
  const _ChoiceTile({
    required this.selected,
    required this.onTap,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.radio,
  });
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(2),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: selected ? context.cs.primary : context.cs.outline, width: selected ? 1.6 : 1),
              color: selected ? context.cs.primary.withValues(alpha: 0.05) : null,
            ),
            child: Row(children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(subtitle, style: context.tt.bodySmall),
                ]),
              ),
              radio,
            ]),
          ),
        ),
      );
}

class _AddressView extends StatelessWidget {
  final Address a;
  const _AddressView(this.a);
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: context.cs.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(2)),
          child: Icon(a.label == 'Office' ? Icons.business_outlined : Icons.home_outlined, color: context.cs.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(a.name.isEmpty ? a.label : a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
              const SizedBox(width: 8),
              StatusChip(a.label, context.cs.primary),
            ]),
            const SizedBox(height: 4),
            Text(a.phone, style: context.tt.bodySmall),
            const SizedBox(height: 2),
            Text(a.full, style: const TextStyle(height: 1.35)),
          ]),
        ),
      ]);
}

class _AddressPicker extends StatelessWidget {
  final Address? selected;
  const _AddressPicker({this.selected});
  @override
  Widget build(BuildContext context) {
    final addresses = context.watch<AccountProvider>().addresses;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Text('Choose address', style: context.tt.titleLarge),
        const SizedBox(height: 12),
        for (final a in addresses)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () => Navigator.pop(context, a),
              child: Row(children: [
                Expanded(child: _AddressView(a)),
                Icon(selected?.id == a.id ? Icons.radio_button_checked : Icons.radio_button_off, color: context.cs.primary),
              ]),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () async {
            final a = await context.push<Address>(const AddressFormScreen());
            if (a != null && context.mounted) Navigator.pop(context, a);
          },
          icon: const Icon(Icons.add),
          label: const Text('Add new address'),
        ),
      ]),
    );
  }
}
