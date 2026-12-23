import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../account/address_form_screen.dart';
import 'coupon_sheet.dart';
import 'checkout_parts.dart';
import 'choose_payment_screen.dart';
import '../../widgets/app_header.dart';
import '../../widgets/checkout_steps.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Address? _address;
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
    if (q.couponError != null) context.snack(q.couponError!, error: true);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickAddress() async {
    final a = await pickAddress(context, _address);
    if (a != null && mounted) setState(() => _address = a);
  }

  /// Nothing is ordered yet: the payment step places the order.
  void _toPayment() {
    if (_address == null) {
      context.snack('Please add a delivery address', error: true);
      return;
    }
    context.push(
      ChoosePaymentScreen(
        address: _address!,
        note: _note.text.trim(),
        // changed there: show the same one here on the way back
        onAddressChanged: (a) {
          if (mounted) setState(() => _address = a);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final multi = context.multiVendor;
    final c = context.read<CatalogProvider>().c;
    final groups = cart.groups(multiVendor: multi, onlySelected: true);
    final t = cart.totals(multiVendor: multi);
    final account = context.watch<AccountProvider>();
    if (_address != null &&
        !account.addresses.any((a) => a.id == _address!.id) &&
        account.addresses.isNotEmpty) {
      _address = account.defaultAddress;
    }

    if (cart.selected.isEmpty) {
      return Scaffold(
        appBar: AppHeader(title: const Text('Checkout')),
        body: const EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'Nothing to check out',
          message: 'Select items in your cart first.',
        ),
      );
    }

    return Scaffold(
      appBar: AppHeader(title: const Text('Checkout')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const CheckoutSteps(current: 1),
              const SizedBox(height: 12),
              CheckoutSection(
                'Delivery address',
                _address == null
                    ? OutlinedButton.icon(
                        onPressed: () async {
                          final a = await context.push<Address>(
                            const AddressFormScreen(),
                          );
                          if (a != null) setState(() => _address = a);
                        },
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Add delivery address'),
                      )
                    : AddressView(_address!),
                trailing: _address == null
                    ? null
                    : TextButton(
                        onPressed: _pickAddress,
                        child: const Text('Change'),
                      ),
              ),
              for (final e in groups.entries) ...[
                _StoreItems(
                  vendor: multi ? c.vendor(e.key) : null,
                  items: e.value,
                  storeId: e.key,
                ),
                const SizedBox(height: 12),
              ],
              CheckoutSection(
                'Coupon',
                cart.coupon == null
                    ? OutlinedButton.icon(
                        onPressed: () => showCouponSheet(context),
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: const Text('Apply coupon'),
                      )
                    : Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${cart.coupon!.code} · ${cart.coupon!.title}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: cart.removeCoupon,
                            child: const Text('Remove'),
                          ),
                        ],
                      ),
              ),
              CheckoutSection(
                'Order note',
                TextField(
                  controller: _note,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Delivery instructions, gift message… (optional)',
                  ),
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
          child: Row(
            children: [
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total', style: context.tt.bodySmall),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        context.money(t.total),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.cs.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _toPayment,
                  child: const Text('Continue to payment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One store's items, laid out like the cart but read only.
class _StoreItems extends StatelessWidget {
  final Vendor? vendor;
  final List<CartItem> items;
  final int storeId; // 0 in single-vendor mode
  const _StoreItems({
    required this.vendor,
    required this.items,
    required this.storeId,
  });

  @override
  Widget build(BuildContext context) {
    final v = vendor;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (v != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  VendorLogo(v, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                          style: context.tt.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
          ],
          for (final item in items) _ItemRow(item),
          StoreTotalsBar(storeId),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final CartItem item;
  const _ItemRow(this.item);

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final original = p.originalPrice(options: item.options);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppImage(
            p.thumbnail,
            width: 84 * ImageShapes.product,
            height: 84,
            radius: 12,
            fit: BoxFit.cover,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (item.options.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(item.optionsLabel, style: context.tt.bodySmall),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: PriceRow(
                        price: item.unitPrice,
                        original: original > item.unitPrice + 0.004
                            ? original
                            : null,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Qty ${item.qty}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
