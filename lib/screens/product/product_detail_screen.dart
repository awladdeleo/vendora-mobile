import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/add_to_cart_sheet.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../cart/cart_screen.dart';
import '../chat/chat_screen.dart';
import '../checkout/checkout_screen.dart';
import '../compare/compare_screen.dart';
import '../coupons/coupons_screen.dart';
import '../flash/flash_sale_screen.dart';
import '../shop/product_list_screen.dart';
import '../store/store_detail_screen.dart';
import '../support/ticket_create_screen.dart';
import 'image_viewer_screen.dart';
import 'reviews_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final Map<String, String> _opts = widget.product.defaultOptions;
  int _qty = 1;
  int _img = 0;
  bool _expanded = false;
  final _pager = PageController();

  Product get p => widget.product;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _addToCart({bool buyNow = false}) {
    final cart = context.read<CartProvider>();
    if (!cart.add(p, qty: _qty, options: Map.of(_opts))) {
      context.snack('Only ${p.stock - cart.quantityOf(p)} more available', error: true);
      return;
    }
    if (buyNow) {
      cart.selectOnly(p.id);
      context.push(const CheckoutScreen());
    } else {
      context.snack('Added to cart',
          action: SnackBarAction(label: 'VIEW', textColor: Colors.white, onPressed: () => context.push(const CartScreen(standalone: true))));
    }
  }

  Future<void> _chat(Vendor? v) async {
    if (!await ensureLoggedIn(context, reason: 'Sign in to chat with the seller.') || !mounted) return;
    if (v == null || !context.multiVendor) {
      context.push(TicketCreateScreen(initialSubject: 'Question about ${p.name}', initialCategory: 'Product'));
    } else {
      context.push(ChatScreen(vendor: v, product: p));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final c = cat.c;
    final vendor = c.vendor(p.vendorId);
    final brand = c.brand(p.brandId);
    final multi = context.multiVendor;
    final unit = p.unitPrice(options: _opts, qty: _qty);
    final original = p.originalPrice(options: _opts);
    final inCompare = context.select<WishlistProvider, bool>((w) => w.inCompare(p.id));
    final wide = context.width >= 900;

    final gallery = _Gallery(
      product: p,
      controller: _pager,
      index: _img,
      onChanged: (i) => setState(() => _img = i),
      height: wide ? 460 : context.width.clamp(280, 460),
    );

    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (p.onFlashSale) _FlashBar(p),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, runSpacing: 4, children: [
            Text(context.money(unit), style: context.tt.headlineSmall?.copyWith(color: p.hasDiscount ? AppColors.accent : null)),
            if (original > unit + 0.004) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(context.money(original),
                    style: TextStyle(decoration: TextDecoration.lineThrough, color: context.cs.onSurfaceVariant)),
              ),
              Padding(padding: const EdgeInsets.only(bottom: 3), child: DiscountBadge(((original - unit) / original * 100), flash: p.onFlashSale)),
            ],
          ]),
          const SizedBox(height: 2),
          Text('Inclusive of VAT', style: context.tt.bodySmall),
          const SizedBox(height: 10),
          Text(p.name, style: context.tt.titleLarge?.copyWith(fontSize: 20, height: 1.3)),
          const SizedBox(height: 8),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
            InkWell(
              onTap: () => context.push(ReviewsScreen(product: p)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                RatingStars(p.rating),
                const SizedBox(width: 4),
                Text('${p.rating.toStringAsFixed(1)} (${p.reviewCount} reviews)', style: context.tt.bodySmall),
              ]),
            ),
            if (p.sold > 0) Text('${compactNumber(p.sold)} sold', style: context.tt.bodySmall),
            if (brand != null)
              InkWell(
                onTap: () => context.push(ProductListScreen(query: ProductQuery(title: brand.name, brandId: brand.id))),
                child: Text('Brand: ${brand.name}', style: TextStyle(color: context.cs.primary, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            StatusChip(
              !p.inStock ? 'Out of stock' : (p.lowStock ? 'Only ${p.stock} left' : 'In stock'),
              !p.inStock ? AppColors.danger : (p.lowStock ? AppColors.warning : AppColors.success),
              icon: !p.inStock ? Icons.block : Icons.inventory_2_outlined,
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                final err = context.read<WishlistProvider>().toggleCompare(p.id);
                if (err != null) {
                  context.snack(err, error: true);
                } else {
                  context.snack(inCompare ? 'Removed from compare' : 'Added to compare',
                      action: SnackBarAction(label: 'VIEW', textColor: Colors.white, onPressed: () => context.push(const CompareScreen())));
                }
              },
              icon: Icon(inCompare ? Icons.check_box : Icons.compare_arrows, size: 18),
              label: Text(inCompare ? 'In compare' : 'Compare'),
            ),
          ]),
        ]),
      ),
      _Section(
        child: InkWell(
          onTap: () => context.push(const CouponsScreen()),
          child: Row(children: [
            const Icon(Icons.confirmation_number_outlined, color: AppColors.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final cp in c.coupons.where((x) => x.expiresAt.isAfter(DateTime.now()) && (x.vendorId == null || x.vendorId == p.vendorId)).take(3))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(cp.code, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ]),
            ),
            const Text('Get coupons', style: TextStyle(fontWeight: FontWeight.w600)),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
      if (p.options.isNotEmpty || p.inStock)
        _Section(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final o in p.options) ...[
              OptionSelector(option: o, selected: _opts[o.name], onSelect: (v) => setState(() => _opts[o.name] = v)),
              const SizedBox(height: 16),
            ],
            Row(children: [
              const Text('Quantity', style: TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              QtyStepper(value: _qty, max: p.stock.clamp(1, 999), onChanged: (v) => setState(() => _qty = v)),
            ]),
            if (p.wholesale.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Wholesale pricing', style: context.tt.titleSmall),
              const SizedBox(height: 8),
              Row(children: [
                for (final t in p.wholesale)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _qty >= t.minQty ? AppColors.success.withValues(alpha: 0.12) : context.cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(color: _qty >= t.minQty ? AppColors.success : Colors.transparent),
                      ),
                      child: Column(children: [
                        Text('${t.minQty}+ pcs', style: context.tt.bodySmall),
                        Text(context.money(p.unitPrice(options: _opts, qty: t.minQty)), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
              ]),
            ],
          ]),
        ),
      _Section(
        child: Column(children: [
          _DeliveryRow(Icons.location_on_outlined, 'Deliver to',
              context.watch<AccountProvider>().defaultAddress?.full ?? 'Add an address at checkout'),
          _DeliveryRow(Icons.local_shipping_outlined, p.freeShipping ? 'Free shipping' : 'Standard shipping', p.shippingInfo,
              color: p.freeShipping ? AppColors.success : null),
          if (p.warranty.isNotEmpty) _DeliveryRow(Icons.verified_user_outlined, 'Warranty', p.warranty),
          _DeliveryRow(Icons.assignment_return_outlined, 'Returns', p.returnPolicy),
          _DeliveryRow(Icons.payments_outlined, 'Payment', p.cashOnDelivery ? 'Cash on delivery available' : 'Online payment only'),
        ]),
      ),
      if (multi && vendor != null) _Section(child: _VendorCard(vendor: vendor, onChat: () => _chat(vendor))),
      _Section(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Description', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.55)),
            secondChild: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                '${p.description}\n\nCrafted for everyday use and backed by ${vendor?.name ?? 'our store'}\'s quality guarantee. '
                'Each order is inspected before dispatch and shipped in protective packaging.',
                style: const TextStyle(height: 1.55),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in p.tags)
                  ActionChip(
                    label: Text('#$t', style: const TextStyle(fontSize: 12)),
                    onPressed: () => context.push(ProductListScreen(query: ProductQuery(title: '#$t', text: t))),
                  ),
              ]),
            ]),
          ),
          TextButton(onPressed: () => setState(() => _expanded = !_expanded), child: Text(_expanded ? 'Show less' : 'Read more')),
        ]),
      ),
      _Section(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Specifications', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(3)},
              border: TableBorder.all(color: context.cs.outline),
              children: [
                for (final (i, e) in p.specs.entries.indexed)
                  TableRow(
                    decoration: BoxDecoration(color: i.isEven ? context.cs.surfaceContainerHigh : null),
                    children: [
                      Padding(padding: const EdgeInsets.all(10), child: Text(e.key, style: TextStyle(color: context.cs.onSurfaceVariant))),
                      Padding(padding: const EdgeInsets.all(10), child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w600))),
                    ],
                  ),
              ],
            ),
          ),
        ]),
      ),
      _Section(child: _ReviewsPreview(p)),
    ]);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '${AppConfig.apiBaseUrl.replaceAll('/api', '')}/product/${p.id}'));
              context.snack('Product link copied to clipboard');
            },
          ),
          WishlistButton(p, size: 22, filledBg: false),
          const CartIconButton(),
        ],
      ),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Padding(padding: const EdgeInsets.all(16), child: gallery)),
                      Expanded(child: info),
                    ])
                  : Column(children: [gallery, info]),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Column(children: [
            if (multi && vendor != null) ...[
              SectionHeader('More from ${vendor.name}', onSeeAll: () => context.push(StoreDetailScreen(vendor: vendor))),
              ProductCarousel(cat.byVendor(vendor.id).where((x) => x.id != p.id).take(10).toList()),
            ],
            SectionHeader('You may also like',
                onSeeAll: () => context.push(ProductListScreen(query: ProductQuery(title: c.category(p.categoryId)!.name, categoryId: p.categoryId)))),
            ProductCarousel(cat.related(p)),
            const SizedBox(height: 24),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: context.cs.surface, border: Border(top: BorderSide(color: context.cs.outline))),
          child: Row(children: [
            if (multi && vendor != null)
              _BarIcon(Icons.storefront_outlined, 'Store', () => context.push(StoreDetailScreen(vendor: vendor))),
            _BarIcon(Icons.chat_bubble_outline, 'Chat', () => _chat(vendor)),
            const SizedBox(width: 8),
            if (p.inStock) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(side: BorderSide(color: context.cs.primary), foregroundColor: context.cs.primary),
                  onPressed: () => _addToCart(),
                  child: const Text('Add to cart'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: () => _addToCart(buyNow: true), child: const Text('Buy now'))),
            ] else
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.snack("We'll notify you when it's back in stock"),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Notify me'),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  final Product product;
  final PageController controller;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;
  const _Gallery({required this.product, required this.controller, required this.index, required this.onChanged, required this.height});

  @override
  Widget build(BuildContext context) {
    final imgs = product.images;
    return Column(children: [
      SizedBox(
        height: height,
        child: Stack(children: [
          PageView.builder(
            controller: controller,
            itemCount: imgs.length,
            onPageChanged: onChanged,
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => context.push(ImageViewerScreen(images: imgs, initial: i)),
              child: Hero(
                tag: i == 0 ? 'p-${product.id}-0' : 'img-${product.id}-$i',
                child: AppImage(imgs[i], fit: BoxFit.contain, padding: const EdgeInsets.all(20), background: context.cs.surface),
              ),
            ),
          ),
          if (imgs.length > 1)
            Positioned(
              right: 14,
              bottom: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(2)),
                child: Text('${index + 1}/${imgs.length}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ),
        ]),
      ),
      if (imgs.length > 1)
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            itemCount: imgs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => controller.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: i == index ? context.cs.primary : context.cs.outline, width: i == index ? 2 : 1),
                ),
                child: AppImage(imgs[i], width: 60, height: 60, radius: 8, fit: BoxFit.contain, padding: const EdgeInsets.all(4)),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _FlashBar extends StatelessWidget {
  final Product p;
  const _FlashBar(this.p);
  @override
  Widget build(BuildContext context) {
    final f = p.flash!;
    final sale = context.read<CatalogProvider>().c.flashSales.where((s) => s.id == f.flashSaleId).firstOrNull;
    return InkWell(
      onTap: sale == null ? null : () => context.push(FlashSaleScreen(sale: sale)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(gradient: AppColors.saleGradient, borderRadius: BorderRadius.circular(2)),
        child: Row(children: [
          const Icon(Icons.bolt, color: Colors.white),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sale?.title ?? 'Flash sale', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              if (f.totalStock > 0) Text('${f.sold}/${f.totalStock} claimed', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
            ]),
          ),
          if (context.width >= 380) const Text('Ends in ', style: TextStyle(color: Colors.white, fontSize: 12)),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Countdown(endsAt: f.endsAt, light: true, size: 11))),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final Widget child;
  const _Section({required this.child});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Card(child: Padding(padding: const EdgeInsets.all(14), child: child)),
      );
}

class _DeliveryRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color? color;
  const _DeliveryRow(this.icon, this.title, this.value, {this.color});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: color ?? context.cs.onSurfaceVariant),
          const SizedBox(width: 12),
          SizedBox(width: 96, child: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: color))),
          Expanded(child: Text(value, style: TextStyle(color: context.cs.onSurfaceVariant))),
        ]),
      );
}

class _VendorCard extends StatelessWidget {
  final Vendor vendor;
  final VoidCallback onChat;
  const _VendorCard({required this.vendor, required this.onChat});
  @override
  Widget build(BuildContext context) {
    final v = vendor;
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    Widget stat(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(label, style: context.tt.bodySmall),
          ]),
        );
    return Column(children: [
      Row(children: [
        VendorLogo(v, size: 50),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(v.name, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              if (v.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: AppColors.info)),
            ]),
            Text(v.location, style: context.tt.bodySmall),
          ]),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
          onPressed: () {
            final now = context.read<AccountProvider>().toggleFollow(v.id);
            context.snack(now ? 'Following ${v.name}' : 'Unfollowed ${v.name}');
          },
          child: Text(following ? 'Following' : 'Follow'),
        ),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        stat(v.rating.toStringAsFixed(1), 'Rating'),
        stat(compactNumber(v.reviewCount), 'Reviews'),
        stat(compactNumber(v.productCount), 'Products'),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: onChat,
            icon: const Icon(Icons.chat_bubble_outline, size: 18),
            label: const Text('Chat'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: () => context.push(StoreDetailScreen(vendor: v)),
            icon: const Icon(Icons.storefront_outlined, size: 18),
            label: const Text('Visit store'),
          ),
        ),
      ]),
    ]);
  }
}

class _ReviewsPreview extends StatelessWidget {
  final Product p;
  const _ReviewsPreview(this.p);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Ratings & Reviews', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => context.push(ReviewsScreen(product: p)), child: const Text('See all')),
        ]),
        RatingSummary(p),
        const Divider(height: 28),
        if (p.reviews.isEmpty)
          Text('No reviews yet. Be the first after you purchase!', style: context.tt.bodySmall)
        else
          for (final r in p.reviews.take(2)) ReviewTile(r),
      ]);
}

class _BarIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _BarIcon(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(2),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 22),
            Text(label, style: const TextStyle(fontSize: 11)),
          ]),
        ),
      );
}
