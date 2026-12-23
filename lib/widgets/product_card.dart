import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../screens/product/product_detail_screen.dart';
import '../state/catalog_provider.dart';
import '../state/wishlist_provider.dart';
import 'add_to_cart_sheet.dart';
import 'common.dart';
import '../screens/home/home_screen.dart' show openBanner;

class WishlistButton extends StatelessWidget {
  final Product product;
  final double size;
  final bool filledBg;
  const WishlistButton(this.product, {super.key, this.size = 18, this.filledBg = true});
  @override
  Widget build(BuildContext context) {
    final on = context.select<WishlistProvider, bool>((w) => w.contains(product.id));
    return Material(
      color: filledBg ? context.cs.surface.withValues(alpha: 0.92) : Colors.transparent,
      shape: const CircleBorder(),
      elevation: filledBg ? 1 : 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          final added = context.read<WishlistProvider>().toggle(product.id);
          context.snack(added ? 'Added to wishlist' : 'Removed from wishlist');
        },
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              on ? Icons.favorite : Icons.favorite_border,
              key: ValueKey(on),
              size: size,
              color: on ? AppColors.danger : context.cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Grid product card.
class ProductCard extends StatelessWidget {
  final Product product;
  final double? width;
  const ProductCard(this.product, {super.key, this.width});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final vendor = context.read<CatalogProvider>().c.vendor(p.vendorId);
    final multi = context.multiVendor;
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(ProductDetailScreen(product: p)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // exactly the picture's shape, so no band shows above or below it
            Flexible(
              child: AspectRatio(
              aspectRatio: ImageShapes.product,
              child: Stack(children: [
                Positioned.fill(
                  // No Hero here: the same product can appear in several lists on
                  // one screen, and duplicate hero tags break page transitions.
                  child: AppImage(p.thumbnail, fit: BoxFit.cover, background: context.cs.surface),
                ),
                if (p.hasDiscount) Positioned(left: 8, top: 8, child: DiscountBadge(p.activeDiscount, flash: p.onFlashSale)),
                if (!p.hasDiscount && p.isNew)
                  Positioned(left: 8, top: 8, child: StatusChip('NEW', AppColors.success)),
                Positioned(right: 6, top: 6, child: WishlistButton(p)),
                if (!p.inStock)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                      alignment: Alignment.center,
                      child: const Text('Out of stock', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (multi && vendor != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(children: [
                      Icon(Icons.storefront_outlined, size: 12, color: context.cs.onSurfaceVariant),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(vendor.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                      ),
                    ]),
                  ),
                SizedBox(
                  height: 36,
                  child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.35)),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  RatingInline(p.rating, size: 11),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(p.sold > 0 ? '${compactNumber(p.sold)} sold' : '(${reviewCount(p.reviewCount)})', maxLines: 1, style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                  ),
                ]),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  // kept to one line: a second one would take height from the picture
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: PriceRow(price: p.salePrice, original: p.hasDiscount ? p.price : null, fontSize: 15),
                    ),
                  ),
                  _QuickAdd(p),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _QuickAdd extends StatelessWidget {
  final Product p;
  const _QuickAdd(this.p);
  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: p.inStock ? AppColors.headerGradient : null,
            color: p.inStock ? null : context.cs.outline,
            borderRadius: BorderRadius.circular(4),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: p.inStock ? () => showAddToCartSheet(context, p) : null,
            child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.add_shopping_cart, size: 16, color: AppColors.store.onHeader)),
          ),
        ),
      );
}

/// List-style product row.
class ProductListTile extends StatelessWidget {
  final Product product;
  const ProductListTile(this.product, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = product;
    final cat = context.read<CatalogProvider>().c;
    final vendor = cat.vendor(p.vendorId);
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push(ProductDetailScreen(product: p)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          AppImage(p.thumbnail, width: 110 * ImageShapes.product, height: 110, radius: 12, fit: BoxFit.cover),
          if (p.hasDiscount) Positioned(left: 6, top: 6, child: DiscountBadge(p.activeDiscount, flash: p.onFlashSale)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.3))),
              WishlistButton(p, filledBg: false),
            ]),
            if (context.multiVendor && vendor != null) Text(vendor.name, style: context.tt.bodySmall),
            const SizedBox(height: 4),
            Row(children: [
              Flexible(child: RatingInline(p.rating, count: p.reviewCount, size: 12)),
              if (p.sold > 0) ...[
                const SizedBox(width: 8),
                Text('${compactNumber(p.sold)} sold', style: context.tt.bodySmall),
              ],
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: PriceRow(price: p.salePrice, original: p.hasDiscount ? p.price : null)),
              _QuickAdd(p),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Horizontally scrolling product row used on the home page.
class ProductCarousel extends StatelessWidget {
  final List<Product> products;
  final double cardWidth;
  /// A tall banner shown before the first product (the website's product-with-banner block).
  final PromoBanner? leading;
  const ProductCarousel(this.products, {super.key, this.cardWidth = 168, this.leading});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: productCardExtent(context, cardWidth),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: products.length + (leading == null ? 0 : 1),
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final banner = leading;
            if (banner == null) return ProductCard(products[i], width: cardWidth);
            if (i > 0) return ProductCard(products[i - 1], width: cardWidth);
            return SizedBox(
              width: productCardExtent(context, cardWidth) * (banner.aspectRatio ?? 0.65),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: InkWell(onTap: () => openBanner(context, banner), child: AppImage(banner.image, fit: BoxFit.cover)),
              ),
            );
          },
        ),
      );
}

/// Sliver grid of product cards.
class SliverProductGrid extends StatelessWidget {
  final List<Product> products;
  final EdgeInsets padding;
  const SliverProductGrid(this.products, {super.key, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16)});
  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: padding,
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) => SliverGrid(
            gridDelegate: productGridDelegate(context, gridWidth: constraints.crossAxisExtent),
            delegate: SliverChildBuilderDelegate((_, i) => ProductCard(products[i]), childCount: products.length),
          ),
        ),
      );
}
