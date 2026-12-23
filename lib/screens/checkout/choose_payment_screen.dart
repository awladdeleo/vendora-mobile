import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/account_provider.dart';
import '../../state/cart_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/checkout_steps.dart';
import '../../widgets/common.dart';
import 'checkout_parts.dart';
import 'order_success_screen.dart';
import 'payment_screen.dart';

/// The payment step: pick how to pay, see the total, then place the order.
/// Cash on delivery ends here; an online method goes on to its payment page.
class ChoosePaymentScreen extends StatefulWidget {
  final Address address;
  final String note;
  final ValueChanged<Address>? onAddressChanged;
  const ChoosePaymentScreen({
    super.key,
    required this.address,
    this.note = '',
    this.onAddressChanged,
  });
  @override
  State<ChoosePaymentScreen> createState() => _ChoosePaymentScreenState();
}

class _ChoosePaymentScreenState extends State<ChoosePaymentScreen> {
  PaymentMethod? _picked;
  bool _placing = false;
  late Address _address = widget.address;

  Future<void> _changeAddress() async {
    final a = await pickAddress(context, _address);
    if (a == null || !mounted) return;
    setState(() => _address = a);
    widget.onAddressChanged?.call(a);
  }

  Future<void> _quote() async {
    final q = await context.read<CartProvider>().refreshQuote();
    if (mounted && q?.couponError != null) {
      context.snack(q!.couponError!, error: true);
    }
  }

  Future<void> _placeOrder(PaymentMethod method) async {
    final cart = context.read<CartProvider>();
    final orders = context.read<OrderProvider>();
    final account = context.read<AccountProvider>();
    final items = cart.selected;
    setState(() => _placing = true);
    try {
      final order = await orders.place(
        OrderDraft(
          items: items,
          address: _address,
          payment: method,
          couponCode: cart.coupon?.code,
          note: widget.note,
        ),
      );
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => method.isCod || order.paymentUrl == null
                ? OrderSuccessScreen(order: order)
                : PaymentScreen(order: order),
          ),
          (r) => r.isFirst,
        );
      }
      cart.removePurchased(items);
      account.refreshNotifications();
    } on ApiException catch (e) {
      if (!mounted) return;
      context.snack(e.message, error: true);
      // prices, stock or the coupon changed since the quote
      if (e.status == 422) _quote();
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final t = cart.totals(multiVendor: context.multiVendor);
    // what the server allows for this cart: cash on delivery only when every
    // item allows it. Before its answer arrives, the store's list.
    final methods = cart.quote?.paymentMethods ?? PaymentMethod.all;
    final method = methods.contains(_picked) ? _picked : methods.firstOrNull;
    final total = context.money(t.total);

    return PopScope(
      // leaving now would hide whether the order went through
      canPop: !_placing,
      child: Scaffold(
        appBar: AppHeader(title: const Text('Payment')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const CheckoutSteps(current: 2),
                const SizedBox(height: 12),
                CheckoutSection(
                  'How would you like to pay?',
                  methods.isEmpty
                      ? const Text(
                          'No payment method is available for these items. Some of them can\'t be paid on delivery and online payment is not enabled. Remove them or contact the store.',
                          style: TextStyle(color: AppColors.danger),
                        )
                      : RadioGroup<PaymentMethod>(
                          groupValue: method,
                          onChanged: (v) => setState(() => _picked = v),
                          child: Column(
                            children: [
                              for (final m in methods)
                                _ChoiceTile(
                                  selected: method == m,
                                  onTap: () => setState(() => _picked = m),
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: m.color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: m.logo.isEmpty
                                        ? Icon(m.icon, color: m.color)
                                        : AppImage(
                                            m.logo,
                                            width: 40,
                                            height: 40,
                                            fit: BoxFit.contain,
                                            padding: const EdgeInsets.all(4),
                                          ),
                                  ),
                                  title: m.name,
                                  subtitle: m.description,
                                  radio: Radio<PaymentMethod>(value: m),
                                ),
                              if (method != null) _WhatNext(method, total),
                            ],
                          ),
                        ),
                ),
                CheckoutSection(
                  'Deliver to',
                  AddressView(_address),
                  trailing: TextButton(
                    onPressed: _placing ? null : _changeAddress,
                    child: const Text('Change'),
                  ),
                ),
                OrderSummary(onRetry: _quote),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: context.cs.surface,
              border: Border(top: BorderSide(color: context.cs.outline)),
            ),
            child: AsyncButton(
              label: method == null || method.isCod
                  ? 'Place order · $total'
                  : 'Pay $total',
              icon: Icons.lock_outline,
              // the price has to be the server's before it is agreed to
              onPressed: method == null || (cart.quoting && !_placing)
                  ? null
                  : () => _placeOrder(method),
            ),
          ),
        ),
      ),
    );
  }
}

/// What happens after the button is pressed, for the picked method.
class _WhatNext extends StatelessWidget {
  final PaymentMethod method;
  final String total;
  const _WhatNext(this.method, this.total);
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.cs.primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: context.cs.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            method.isCod
                ? 'Keep $total ready. You pay the delivery person when the order arrives.'
                : 'Next, the secure ${method.name} page opens to take the payment.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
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
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: selected ? context.cs.primary : context.cs.outline,
            width: selected ? 1.6 : 1,
          ),
          color: selected ? context.cs.primary.withValues(alpha: 0.05) : null,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(subtitle, style: context.tt.bodySmall),
                ],
              ),
            ),
            radio,
          ],
        ),
      ),
    ),
  );
}
