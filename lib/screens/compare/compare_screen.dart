import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/paged.dart';
import '../product/product_detail_screen.dart';
import '../shop/product_list_screen.dart';
import '../../widgets/app_header.dart';

class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistProvider>();
    final c = context.read<CatalogProvider>().c;
    final cat = context.watch<CatalogProvider>();
    final products = cat.byIds(wish.compareIds);
    final loading = cat.pending(wish.compareIds);
    if (loading) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => cat.ensure(wish.compareIds),
      );
    }

    // (label, icon, value, the products that do best on it)
    final rows =
        <(String, IconData, String Function(Product), bool Function(Product))>[
          (
            'Price',
            Icons.sell_outlined,
            (p) => context.money(p.salePrice),
            (p) => products.every((o) => p.salePrice <= o.salePrice),
          ),
          (
            'Rating',
            Icons.star_outline_rounded,
            (p) => '${p.rating.toStringAsFixed(1)} ★ (${p.reviewCount})',
            (p) => p.rating > 0 && products.every((o) => p.rating >= o.rating),
          ),
          (
            'Brand',
            Icons.verified_outlined,
            (p) => c.brand(p.brandId)?.name ?? '—',
            _none,
          ),
          if (context.multiVendor)
            (
              'Store',
              Icons.storefront_outlined,
              (p) => c.vendor(p.vendorId)?.name ?? '—',
              _none,
            ),
          (
            'Category',
            Icons.grid_view_outlined,
            (p) => c.category(p.subCategoryId)?.name ?? '—',
            _none,
          ),
          (
            'Availability',
            Icons.inventory_2_outlined,
            (p) => p.inStock ? p.stockLabel() : 'Out of stock',
            _none,
          ),
          (
            'Shipping',
            Icons.local_shipping_outlined,
            (p) => p.freeShipping ? 'Free' : 'Paid',
            (p) => p.freeShipping,
          ),
          ('Warranty', Icons.shield_outlined, (p) => p.warranty, _none),
          (
            'Returns',
            Icons.assignment_return_outlined,
            (p) => p.returnPolicy,
            _none,
          ),
          (
            'Weight',
            Icons.scale_outlined,
            (p) => p.specs['Weight'] ?? '—',
            _none,
          ),
          (
            'Sold',
            Icons.trending_up_rounded,
            (p) => compactNumber(p.sold),
            (p) => p.sold > 0 && products.every((o) => p.sold >= o.sold),
          ),
        ];

    return Scaffold(
      appBar: AppHeader(
        title: HeaderTitle('Compare', count: '${products.length}/4'),
        actions: [
          if (products.isNotEmpty)
            TextButton(
              onPressed: wish.clearCompare,
              child: const Text('Clear'),
            ),
        ],
      ),
      body: loading
          ? const Padding(padding: EdgeInsets.all(16), child: PageLoader())
          : products.isEmpty
          ? EmptyState(
              icon: Icons.compare_arrows,
              title: 'Nothing to compare',
              message:
                  'Tap "Compare" on up to 4 product pages to see them side by side.',
              actionLabel: 'Browse products',
              onAction: () => context.push(
                const ProductListScreen(query: ProductQuery(title: 'Shop')),
              ),
            )
          : LayoutBuilder(
              builder: (context, box) {
                // one product leaves room for an "add another" column
                final columns = products.length == 1 ? 2 : products.length;
                // two fill the screen; with more, a slice of the next one shows
                final colW =
                    (box.maxWidth - 24 - _gap) / (columns <= 2 ? 2 : 2.25);
                final width = columns * colW + (columns - 1) * _gap;

                Widget line(Widget Function(Product) cell) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < columns; i++) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      SizedBox(
                        width: colW,
                        child: i < products.length ? cell(products[i]) : null,
                      ),
                    ],
                  ],
                );

                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                        width: width,
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < columns; i++) ...[
                                  if (i > 0) const SizedBox(width: _gap),
                                  SizedBox(
                                    width: colW,
                                    height:
                                        (colW - 16) / ImageShapes.product +
                                        16 +
                                        115 *
                                            MediaQuery.textScalerOf(
                                              context,
                                            ).scale(1).clamp(1.0, 1.6),
                                    child: i < products.length
                                        ? _ProductColumn(products[i])
                                        : const _AddColumn(),
                                  ),
                                ],
                              ],
                            ),
                            for (final (label, icon, value, best) in rows) ...[
                              const SizedBox(height: _gap),
                              Container(
                                decoration: BoxDecoration(
                                  color: context.cs.surface,
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: softShadow(context),
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      width: width,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      color: context.cs.primary.withValues(
                                        alpha: 0.09,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            icon,
                                            size: 15,
                                            color: context.cs.primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            label,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: context.cs.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    line((p) {
                                      // only worth marking when the others differ
                                      final win =
                                          best(p) &&
                                          products.any((o) => !best(o));
                                      return Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (win)
                                              const Padding(
                                                padding: EdgeInsets.only(
                                                  right: 4,
                                                  top: 1,
                                                ),
                                                child: Icon(
                                                  Icons.check_circle,
                                                  size: 15,
                                                  color: AppColors.success,
                                                ),
                                              ),
                                            Expanded(
                                              child: Text(
                                                value(p),
                                                style: TextStyle(
                                                  fontSize: label == 'Price'
                                                      ? 15
                                                      : 12.5,
                                                  fontWeight:
                                                      label == 'Price' || win
                                                      ? FontWeight.w800
                                                      : FontWeight.w500,
                                                  color: win
                                                      ? AppColors.success
                                                      : null,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  static bool _none(Product p) => false;
}

/// A compared product: picture, name and add to cart.
class _ProductColumn extends StatelessWidget {
  final Product p;
  const _ProductColumn(this.p);
  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(8),
    onTap: () => context.push(ProductDetailScreen(product: p)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: ImageShapes.product,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppImage(p.thumbnail, radius: 4, fit: BoxFit.cover),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Material(
                    color: context.cs.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(4),
                    child: InkWell(
                      onTap: () =>
                          context.read<WishlistProvider>().toggleCompare(p.id),
                      child: const Padding(
                        padding: EdgeInsets.all(5),
                        child: Icon(Icons.close, size: 16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          p.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 6),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 32),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: p.inStock
              ? () {
                  context.read<CartProvider>().add(p);
                  context.snack('Added to cart');
                }
              : null,
          icon: const Icon(Icons.add_shopping_cart, size: 15),
          label: const Text('Add to cart', style: TextStyle(fontSize: 12)),
        ),
      ],
    ),
  );
}

class _AddColumn extends StatelessWidget {
  const _AddColumn();
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => context.push(
      const ProductListScreen(query: ProductQuery(title: 'Shop')),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.add_circle_outline, size: 34, color: context.cs.primary),
        const SizedBox(height: 8),
        Text(
          'Add another product',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: context.cs.primary,
          ),
        ),
      ],
    ),
  );
}
