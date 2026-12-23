import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../screens/cart/cart_screen.dart';
import '../screens/checkout/checkout_screen.dart';
import '../state/cart_provider.dart';
import 'common.dart';

/// Option chips (size / color / storage …) for a product.
class OptionSelector extends StatelessWidget {
  final ProductOption option;
  final String? selected;
  final ValueChanged<String> onSelect;
  const OptionSelector({super.key, required this.option, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final isColor = option.values.any((v) => v.color != null);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(TextSpan(children: [
        TextSpan(text: '${option.name}: ', style: TextStyle(color: context.cs.onSurfaceVariant)),
        TextSpan(text: selected ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
      ])),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final v in option.values)
          isColor && v.color != null
              ? Tooltip(
                  message: v.label,
                  child: InkWell(
                    onTap: () => onSelect(v.label),
                    customBorder: const CircleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: selected == v.label ? context.cs.primary : Colors.transparent, width: 2),
                      ),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: v.color, shape: BoxShape.circle, border: Border.all(color: context.cs.outline)),
                        child: selected == v.label
                            ? Icon(Icons.check, size: 16, color: v.color!.computeLuminance() > 0.6 ? Colors.black : Colors.white)
                            : null,
                      ),
                    ),
                  ),
                )
              : ChoiceChip(
                  label: Text(v.priceDelta > 0 ? '${v.label}  +${context.money(v.priceDelta)}' : v.label),
                  selected: selected == v.label,
                  onSelected: (_) => onSelect(v.label),
                  showCheckmark: false,
                  selectedColor: context.cs.primary.withValues(alpha: 0.12),
                  side: BorderSide(color: selected == v.label ? context.cs.primary : context.cs.outline),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected == v.label ? context.cs.primary : context.cs.onSurface,
                  ),
                ),
      ]),
    ]);
  }
}

/// Bottom sheet to pick options and quantity, then add to cart or buy now.
Future<void> showAddToCartSheet(BuildContext context, Product p, {bool buyNow = false}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddSheet(product: p, buyNow: buyNow, parent: context),
  );
}

class _AddSheet extends StatefulWidget {
  final Product product;
  final bool buyNow;
  final BuildContext parent;
  const _AddSheet({required this.product, required this.buyNow, required this.parent});
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late final Map<String, String> _opts = widget.product.defaultOptions;
  int _qty = 1;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final unit = p.unitPrice(options: _opts, qty: _qty);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppImage(p.thumbnail, width: 92 * ImageShapes.product, height: 92, radius: 14, fit: BoxFit.cover),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
              const SizedBox(height: 6),
              PriceRow(price: unit, original: p.originalPrice(options: _opts) > unit ? p.originalPrice(options: _opts) : null, fontSize: 15),
              const SizedBox(height: 4),
              Builder(builder: (context) {
                final n = p.variationFor(_opts)?.stock ?? p.stock;
                final low = n <= 0 || (p.countShown(n) && n <= 10);
                return Text(p.stockLabel(n),
                    style: TextStyle(fontSize: 12, color: low ? AppColors.danger : AppColors.success, fontWeight: FontWeight.w600));
              }),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        for (final o in p.options) ...[
          OptionSelector(option: o, selected: _opts[o.name], onSelect: (v) => setState(() => _opts[o.name] = v)),
          const SizedBox(height: 16),
        ],
        Row(children: [
          const Text('Quantity', style: TextStyle(fontWeight: FontWeight.w600)),
          const Spacer(),
          QtyStepper(value: _qty, max: p.stock, onChanged: (v) => setState(() => _qty = v)),
        ]),
        if (p.wholesale.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Bulk discount: ${p.wholesale.map((t) => '${t.minQty}+ → ${t.discountPercent.round()}% off').join(' · ')}',
              style: context.tt.bodySmall?.copyWith(color: AppColors.success)),
        ],
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Total  ', style: TextStyle(color: context.cs.onSurfaceVariant)),
              TextSpan(text: context.money(unit * _qty), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ])),
          ),
          SizedBox(
            width: 150,
            child: FilledButton.icon(
              onPressed: () {
                final cart = context.read<CartProvider>();
                final parent = widget.parent;
                final ok = cart.add(p, qty: _qty, options: Map.of(_opts));
                Navigator.pop(context);
                if (!parent.mounted) return;
                if (!ok) {
                  parent.snack('Not enough stock for that quantity', error: true);
                  return;
                }
                if (widget.buyNow) {
                  cart.selectOnly(p.id);
                  parent.push(const CheckoutScreen());
                } else {
                  parent.snack('Added to cart',
                      action: SnackBarAction(label: 'VIEW', textColor: Colors.white, onPressed: () => parent.push(const CartScreen(standalone: true))));
                }
              },
              icon: Icon(widget.buyNow ? Icons.flash_on : Icons.add_shopping_cart),
              label: Text(widget.buyNow ? 'Buy now' : 'Add to cart'),
            ),
          ),
        ]),
      ]),
    );
  }
}
