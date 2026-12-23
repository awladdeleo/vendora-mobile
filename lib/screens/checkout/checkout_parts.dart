import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/cart_provider.dart';
import '../../widgets/common.dart';
import '../account/address_form_screen.dart';

/// A titled card of the checkout and payment steps.
class CheckoutSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const CheckoutSection(this.title, this.child, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: context.tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    ),
  );
}

/// What the order costs, as the server prices it, with anything wrong in the cart.
class OrderSummary extends StatelessWidget {
  final VoidCallback onRetry;
  const OrderSummary({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final multi = context.multiVendor;
    final t = cart.totals(multiVendor: multi);
    return CheckoutSection(
      'Order summary',
      Column(
        children: [
          if (cart.quote != null)
            for (final problem in cart.quote!.problems)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        problem,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (cart.quoteError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cart.quoteError!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
                ],
              ),
            ),
          // the server's prices are on their way: a skeleton instead of an estimate
          if (cart.quoting && !t.fromServer)
            Shimmer(
              child: Column(
                children: [
                  for (final w in const [0.3, 0.38, 0.22]) ...[
                    Row(
                      children: [
                        Expanded(
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: w,
                            child: const SkeletonBox(height: 12),
                          ),
                        ),
                        const SkeletonBox(width: 70, height: 12),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Divider(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.2,
                          child: SkeletonBox(height: 16),
                        ),
                      ),
                      const SkeletonBox(width: 90, height: 16),
                    ],
                  ),
                ],
              ),
            )
          else ...[
            InfoRow('Subtotal', context.money(t.subtotal)),
            InfoRow(
              multi && t.shipments > 1
                  ? 'Shipping (${t.shipments} stores)'
                  : 'Shipping',
              t.shipping == 0 ? 'FREE' : context.money(t.shipping),
              valueColor: t.shipping == 0 ? AppColors.success : null,
            ),
            if (t.discount > 0)
              InfoRow(
                'Discount',
                '-${context.money(t.discount)}',
                valueColor: AppColors.success,
              ),
            if (t.tax > 0) InfoRow('Tax', context.money(t.tax)),
            const Divider(height: 20),
            InfoRow('Total', context.money(t.total), bold: true),
            if (cart.quoting)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Shimmer(child: SkeletonBox(height: 3)),
              ),
          ],
        ],
      ),
    );
  }
}

/// The foot of a store's card, as on the website: its delivery fee and subtotal.
class StoreTotalsBar extends StatelessWidget {
  final int vendorId;
  const StoreTotalsBar(this.vendorId, {super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final t = cart.storeTotals(vendorId);
    final free = t.shipping == 0;
    final color = context.cs.primary;
    final label = context.tt.bodySmall?.copyWith(color: color);
    final strong = TextStyle(fontWeight: FontWeight.w700, color: color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.cs.surface,
        border: Border(top: BorderSide(color: context.cs.outline)),
      ),
      // the server's prices are on their way
      child: cart.quoting && cart.quote == null
          ? const Shimmer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SkeletonBox(width: 110, height: 14),
                  SkeletonBox(width: 130, height: 14),
                ],
              ),
            )
          : Row(
              children: [
                Icon(Icons.local_shipping_outlined, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: Text.rich(
                    TextSpan(
                      text: 'Delivery: ',
                      style: label,
                      children: [
                        TextSpan(
                          text: free ? 'Free' : context.money(t.shipping),
                          style: strong,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: Text.rich(
                    TextSpan(
                      text: 'Subtotal: ',
                      style: label,
                      children: [
                        TextSpan(
                          text: context.money(t.subtotal),
                          style: strong.copyWith(fontSize: 14),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
    );
  }
}

class AddressView extends StatelessWidget {
  final Address a;
  const AddressView(this.a, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.cs.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Icon(
          a.label == 'Office' ? Icons.business_outlined : Icons.home_outlined,
          color: context.cs.primary,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    a.name.isEmpty ? a.label : a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                // "Home" named "Home": once is enough
                if (a.label.isNotEmpty &&
                    a.name.trim().toLowerCase() !=
                        a.label.trim().toLowerCase() &&
                    a.name.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  StatusChip(a.label, context.cs.primary),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(a.phone, style: context.tt.bodySmall),
            const SizedBox(height: 2),
            Text(a.full, style: const TextStyle(height: 1.35)),
          ],
        ),
      ),
    ],
  );
}

/// Lets the shopper choose a saved address or add one; null when dismissed.
Future<Address?> pickAddress(BuildContext context, Address? selected) =>
    showModalBottomSheet<Address>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddressPicker(selected: selected),
    );

class _AddressPicker extends StatelessWidget {
  final Address? selected;
  const _AddressPicker({this.selected});
  @override
  Widget build(BuildContext context) {
    final addresses = context.watch<AccountProvider>().addresses;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Choose address', style: context.tt.titleLarge),
          const SizedBox(height: 12),
          for (final a in addresses)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => Navigator.pop(context, a),
                child: Row(
                  children: [
                    Expanded(child: AddressView(a)),
                    Icon(
                      selected?.id == a.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: context.cs.primary,
                    ),
                  ],
                ),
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
        ],
      ),
    );
  }
}
