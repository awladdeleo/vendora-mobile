import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../checkout/checkout_screen.dart';
import '../checkout/coupon_sheet.dart';
import '../main_shell.dart';
import '../product/product_detail_screen.dart';
import '../store/store_detail_screen.dart';

class CartScreen extends StatelessWidget {
  final bool standalone;
  const CartScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final cat = context.watch<CatalogProvider>();
    final multi = context.multiVendor;
    final groups = cart.groups(multiVendor: multi);
    final totals = cart.totals(multiVendor: multi);
    final selectedCount = cart.selected.fold<int>(0, (s, i) => s + i.qty);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: standalone,
        title: Text('My Cart${cart.count > 0 ? ' (${cart.count})' : ''}'),
        actions: [
          if (cart.selected.isNotEmpty)
            IconButton(
              tooltip: 'Remove selected',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirmDialog(context,
                    title: 'Remove items?', message: 'Remove ${cart.selected.length} selected item(s) from your cart?', confirm: 'Remove', destructive: true)) {
                  cart.removeSelected();
                }
              },
            ),
        ],
      ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              message: 'Looks like you have not added anything yet. Explore today\'s deals!',
              actionLabel: 'Start shopping',
              onAction: () => standalone ? Navigator.of(context).popUntil((r) => r.isFirst) : MainShell.of(context)?.goTo(ShellTab.home),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              _FreeShippingBar(subtotal: cart.selectedSubtotal),
              const SizedBox(height: 12),
              for (final e in groups.entries) ...[
                _VendorGroup(vendorId: e.key, items: e.value, multi: multi),
                const SizedBox(height: 12),
              ],
              _CouponTile(cart: cart),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    InfoRow('Subtotal ($selectedCount items)', context.money(totals.subtotal)),
                    if (cart.savings > 0.009) InfoRow('You save', '-${context.money(cart.savings)}', valueColor: AppColors.success),
                    InfoRow(multi && totals.shipments > 1 ? 'Shipping (${totals.shipments} stores)' : 'Shipping',
                        totals.shipping == 0 ? 'FREE' : context.money(totals.shipping),
                        valueColor: totals.shipping == 0 ? AppColors.success : null),
                    if (totals.discount > 0) InfoRow('Coupon (${cart.coupon!.code})', '-${context.money(totals.discount)}', valueColor: AppColors.success),
                    InfoRow('VAT (${(AppConfig.vatRate * 100).round()}%)', context.money(totals.tax)),
                    const Divider(height: 20),
                    InfoRow('Total', context.money(totals.total), bold: true),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              SectionHeader('You might also like', padding: const EdgeInsets.fromLTRB(0, 16, 0, 10)),
              SizedBox(
                height: 168 / 0.58,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 10,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => ProductCard(cat.trending[i + 5], width: 168),
                ),
              ),
            ]),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
                decoration: BoxDecoration(color: context.cs.surface, border: Border(top: BorderSide(color: context.cs.outline))),
                child: Row(children: [
                  Checkbox(value: cart.allSelected, onChanged: (v) => cart.selectAll(v ?? false)),
                  if (context.width >= 380) const Text('All'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(context.money(totals.total), style: context.tt.titleLarge?.copyWith(color: context.cs.primary)),
                      ),
                      if (totals.discount + cart.savings > 0.009)
                        Text('Saved ${context.money(totals.discount + cart.savings)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18)),
                    onPressed: cart.selected.isEmpty
                        ? null
                        : () async {
                            if (await ensureLoggedIn(context, reason: 'Sign in to place your order.') && context.mounted) {
                              context.push(const CheckoutScreen());
                            }
                          },
                    child: Text('Checkout ($selectedCount)'),
                  ),
                ]),
              ),
            ),
    );
  }
}

class _FreeShippingBar extends StatelessWidget {
  final double subtotal;
  const _FreeShippingBar({required this.subtotal});
  @override
  Widget build(BuildContext context) {
    final remaining = AppConfig.freeShippingThreshold - subtotal;
    final done = remaining <= 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (done ? AppColors.success : context.cs.primary).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(done ? Icons.celebration_outlined : Icons.local_shipping_outlined, size: 20, color: done ? AppColors.success : context.cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              done ? 'You unlocked FREE standard shipping!' : 'Add ${context.money(remaining)} more per store for FREE shipping',
              style: TextStyle(fontWeight: FontWeight.w600, color: done ? AppColors.success : null, fontSize: 13),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: (subtotal / AppConfig.freeShippingThreshold).clamp(0, 1),
            minHeight: 6,
            color: done ? AppColors.success : context.cs.primary,
            backgroundColor: context.cs.surfaceContainerHighest,
          ),
        ),
      ]),
    );
  }
}

class _VendorGroup extends StatelessWidget {
  final int vendorId;
  final List<CartItem> items;
  final bool multi;
  const _VendorGroup({required this.vendorId, required this.items, required this.multi});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final vendor = multi ? context.read<CatalogProvider>().c.vendor(vendorId) : null;
    final allSel = items.every((i) => i.selected);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        if (vendor != null)
          InkWell(
            onTap: () => context.push(StoreDetailScreen(vendor: vendor)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
              child: Row(children: [
                Checkbox(
                  value: allSel,
                  onChanged: (v) {
                    for (final i in items) {
                      if (i.selected != v) cart.toggle(i);
                    }
                  },
                ),
                VendorLogo(vendor, size: 26),
                const SizedBox(width: 8),
                Expanded(child: Text(vendor.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                const Icon(Icons.chevron_right, size: 20),
              ]),
            ),
          ),
        if (vendor != null) const Divider(),
        for (final item in items) _CartRow(item),
      ]),
    );
  }
}

class _CartRow extends StatelessWidget {
  final CartItem item;
  const _CartRow(this.item);
  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final p = item.product;
    final original = p.originalPrice(options: item.options);
    return Dismissible(
      key: ValueKey(item.key),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) {
        final idx = cart.items.indexOf(item);
        cart.remove(item);
        context.snack('Removed ${p.name}',
            action: SnackBarAction(label: 'UNDO', textColor: Colors.white, onPressed: () => cart.restoreItem(item, idx)));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 12, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(value: item.selected, onChanged: (_) => cart.toggle(item)),
          GestureDetector(
            onTap: () => context.push(ProductDetailScreen(product: p)),
            child: AppImage(p.thumbnail, width: 84, height: 84, radius: 12, fit: BoxFit.contain, padding: const EdgeInsets.all(4)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (item.options.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: context.cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(2)),
                  child: Text(item.optionsLabel, style: context.tt.bodySmall),
                ),
              if (p.lowStock) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Only ${p.stock} left', style: const TextStyle(color: AppColors.danger, fontSize: 11.5))),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: PriceRow(price: item.unitPrice, original: original > item.unitPrice + 0.004 ? original : null, fontSize: 15)),
                QtyStepper(value: item.qty, max: p.stock, compact: true, min: 0, onChanged: (v) {
                  if (v == 0) {
                    final idx = cart.items.indexOf(item);
                    cart.remove(item);
                    context.snack('Removed ${p.name}',
                        action: SnackBarAction(label: 'UNDO', textColor: Colors.white, onPressed: () => cart.restoreItem(item..qty = 1, idx)));
                  } else {
                    cart.setQty(item, v);
                  }
                }),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CouponTile extends StatelessWidget {
  final CartProvider cart;
  const _CouponTile({required this.cart});
  @override
  Widget build(BuildContext context) {
    final c = cart.coupon;
    return Card(
      child: ListTile(
        leading: Icon(Icons.confirmation_number_outlined, color: c == null ? null : AppColors.success),
        title: Text(c == null ? 'Apply a coupon' : '${c.code} applied', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(c == null ? 'Save more on this order' : c.title),
        trailing: c == null
            ? const Icon(Icons.chevron_right)
            : IconButton(icon: const Icon(Icons.close), onPressed: cart.removeCoupon),
        onTap: () => showCouponSheet(context),
      ),
    );
  }
}
