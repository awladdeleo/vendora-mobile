import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';

class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistProvider>();
    final c = context.read<CatalogProvider>().c;
    final products = context.read<CatalogProvider>().byIds(wish.compareIds);
    const colW = 170.0;
    const labelW = 110.0;

    final rows = <(String, String Function(Product))>[
      ('Price', (p) => context.money(p.salePrice)),
      ('Rating', (p) => '${p.rating.toStringAsFixed(1)} ★ (${p.reviews.length})'),
      ('Brand', (p) => c.brand(p.brandId)?.name ?? '—'),
      if (context.multiVendor) ('Store', (p) => c.vendor(p.vendorId)?.name ?? '—'),
      ('Category', (p) => c.category(p.subCategoryId)?.name ?? '—'),
      ('Availability', (p) => p.inStock ? 'In stock (${p.stock})' : 'Out of stock'),
      ('Shipping', (p) => p.freeShipping ? 'Free' : 'Paid'),
      ('Warranty', (p) => p.warranty),
      ('Returns', (p) => p.returnPolicy),
      ('Weight', (p) => p.specs['Weight'] ?? '—'),
      ('Sold', (p) => compactNumber(p.sold)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('Compare (${products.length}/4)'),
        actions: [if (products.isNotEmpty) TextButton(onPressed: wish.clearCompare, child: const Text('Clear'))],
      ),
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.compare_arrows,
              title: 'Nothing to compare',
              message: 'Tap "Compare" on up to 4 product pages to see them side by side.',
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SizedBox(width: labelW),
                    for (final p in products)
                      SizedBox(
                        width: colW,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => context.push(ProductDetailScreen(product: p)),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Stack(children: [
                                    AppImage(p.thumbnail, height: 120, width: double.infinity, radius: 10, fit: BoxFit.contain),
                                    Positioned(
                                      right: 0,
                                      top: 0,
                                      child: IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close, size: 18),
                                        onPressed: () => wish.toggleCompare(p.id),
                                      ),
                                    ),
                                  ]),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    height: 36,
                                    child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: EdgeInsets.zero),
                                      onPressed: p.inStock
                                          ? () {
                                              context.read<CartProvider>().add(p);
                                              context.snack('Added to cart');
                                            }
                                          : null,
                                      child: const Text('Add to cart', style: TextStyle(fontSize: 12.5)),
                                    ),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  for (final (i, r) in rows.indexed)
                    Container(
                      color: i.isEven ? context.cs.surfaceContainerHigh : null,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: labelW,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(r.$1, style: TextStyle(fontWeight: FontWeight.w700, color: context.cs.onSurfaceVariant)),
                          ),
                        ),
                        for (final p in products)
                          SizedBox(
                            width: colW,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                r.$2(p),
                                style: TextStyle(
                                  fontWeight: r.$1 == 'Price' ? FontWeight.w800 : FontWeight.w500,
                                  color: r.$1 == 'Price' ? AppColors.accent : null,
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                ]),
              ),
            ),
    );
  }
}
