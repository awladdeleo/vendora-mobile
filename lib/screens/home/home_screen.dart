import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../account/notifications_screen.dart';
import '../blog/blog_screen.dart';
import '../brand/brands_screen.dart';
import '../coupons/coupons_screen.dart';
import '../flash/flash_sale_screen.dart';
import '../main_shell.dart';
import '../orders/track_order_screen.dart';
import '../product/product_detail_screen.dart';
import '../search/search_screen.dart';
import '../shop/product_list_screen.dart';
import '../store/store_detail_screen.dart';

void openBanner(BuildContext context, PromoBanner b) {
  final c = context.read<CatalogProvider>().c;
  switch (b.action) {
    case BannerAction.flashSale:
      context.push(FlashSaleScreen(sale: c.flashSales.firstWhere((f) => f.id == int.parse(b.value))));
    case BannerAction.category:
      final cat = c.category(int.parse(b.value))!;
      context.push(ProductListScreen(query: ProductQuery(title: cat.name, categoryId: cat.id)));
    case BannerAction.vendor:
      context.push(StoreDetailScreen(vendor: c.vendor(int.parse(b.value))!));
    case BannerAction.brand:
      context.push(ProductListScreen(query: ProductQuery(title: c.brand(int.parse(b.value))!.name, brandId: int.parse(b.value))));
    case BannerAction.search:
      context.push(ProductListScreen(query: ProductQuery(title: b.value.isEmpty ? b.title : b.value, text: b.value.isEmpty ? null : b.value)));
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _forYouCount = 20;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
        final total = context.read<CatalogProvider>().c.products.length;
        if (_forYouCount < total) setState(() => _forYouCount = (_forYouCount + 12).clamp(0, total));
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final c = cat.c;
    final user = context.watch<AuthProvider>().user;
    final unread = context.watch<AccountProvider>().unreadNotifications;
    final multi = context.multiVendor;
    final flash = cat.activeFlashSale;
    final forYou = cat.recommended.take(_forYouCount).toList();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => cat.load(),
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverAppBar(
              floating: true,
              snap: true,
              toolbarHeight: 64,
              titleSpacing: 16,
              title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user == null ? 'Hello there 👋' : 'Hi, ${user.firstName} 👋',
                    style: context.tt.titleLarge?.copyWith(fontSize: 18)),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(Icons.location_on_outlined, size: 14, color: context.cs.primary),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text('Deliver to Dhaka 1213',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.bodySmall?.copyWith(color: context.cs.primary, fontWeight: FontWeight.w600)),
                  ),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: context.cs.primary),
                ]),
              ]),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () async {
                    if (await ensureLoggedIn(context) && context.mounted) context.push(const NotificationsScreen());
                  },
                  icon: CountBadge(count: unread, child: const Icon(Icons.notifications_none_rounded)),
                ),
                const CartIconButton(),
                const SizedBox(width: 4),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SearchBarButton(onTap: () => context.push(const SearchScreen())),
              ),
            ),
            if (c.banners.isNotEmpty) SliverToBoxAdapter(child: _BannerCarousel(c.banners)),
            SliverToBoxAdapter(child: _CategoryStrip(c.categories)),
            SliverToBoxAdapter(child: _QuickLinks(multi: multi)),
            if (flash != null) SliverToBoxAdapter(child: _FlashSection(flash, cat.flashProducts(flash))),
            if (multi)
              SliverToBoxAdapter(
                child: Column(children: [
                  SectionHeader('Top Stores', subtitle: 'Verified sellers you will love',
                      onSeeAll: () => MainShell.of(context)?.goTo(ShellTab.stores)),
                  SizedBox(
                    height: 196,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: c.vendors.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => StoreMiniCard(c.vendors[i]),
                    ),
                  ),
                ]),
              ),
            SliverToBoxAdapter(
              child: Column(children: [
                SectionHeader('Trending Now', subtitle: 'Most loved this week',
                    onSeeAll: () => context.push(const ProductListScreen(query: ProductQuery(title: 'Trending Now'), initialSort: SortOption.popular))),
                ProductCarousel(cat.trending.take(12).toList()),
              ]),
            ),
            if (c.coupons.isNotEmpty) SliverToBoxAdapter(child: _CouponStrip(c.coupons.first)),
            SliverToBoxAdapter(
              child: Column(children: [
                SectionHeader('New Arrivals', subtitle: 'Fresh drops from our stores',
                    onSeeAll: () => context.push(const ProductListScreen(query: ProductQuery(title: 'New Arrivals', onlyNew: true), initialSort: SortOption.newest))),
                ProductCarousel(cat.newArrivals.take(12).toList()),
              ]),
            ),
            SliverToBoxAdapter(
              child: Column(children: [
                SectionHeader('Top Brands', onSeeAll: () => context.push(const BrandsScreen())),
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: c.brands.take(16).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (_, i) {
                      final b = c.brands[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(2),
                        onTap: () => context.push(ProductListScreen(query: ProductQuery(title: b.name, brandId: b.id))),
                        child: SizedBox(
                          width: 70,
                          child: Column(children: [
                            LetterLogo(b.initials, b.color, size: 58, circle: true),
                            const SizedBox(height: 6),
                            Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ),
            SliverToBoxAdapter(
              child: Column(children: [
                SectionHeader('Top Rated', subtitle: 'Highest customer ratings',
                    onSeeAll: () => context.push(const ProductListScreen(query: ProductQuery(title: 'Top Rated'), initialSort: SortOption.rating))),
                ProductCarousel(cat.topRated.take(12).toList()),
              ]),
            ),
            SliverToBoxAdapter(
              child: Column(children: [
                SectionHeader('From the Blog', onSeeAll: () => context.push(const BlogScreen())),
                SizedBox(
                  height: 236,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: c.blogs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => SizedBox(width: 260, child: BlogCard(c.blogs[i])),
                  ),
                ),
              ]),
            ),
            const SliverToBoxAdapter(child: SectionHeader('Just For You', subtitle: 'Picked based on what is popular')),
            SliverProductGrid(forYou),
            if (_forYouCount < c.products.length)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.only(bottom: 24), child: Center(child: CircularProgressIndicator())),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

class _BannerCarousel extends StatefulWidget {
  final List<PromoBanner> banners;
  const _BannerCarousel(this.banners);
  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final _ctrl = PageController(viewportFraction: 0.92);
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_ctrl.hasClients || widget.banners.length < 2) return;
      final next = (_i + 1) % widget.banners.length;
      _ctrl.animateToPage(next, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.width >= 900 ? 240.0 : 168.0;
    return Column(children: [
      SizedBox(
        height: h,
        child: PageView.builder(
          controller: _ctrl,
          itemCount: widget.banners.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) {
            final b = widget.banners[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Material(
                borderRadius: BorderRadius.circular(2),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openBanner(context, b),
                  child: Ink(
                    decoration: BoxDecoration(gradient: b.gradient),
                    // the store's slider image, with its title on a soft shade
                    child: Stack(fit: StackFit.expand, children: [
                      if (b.image.isNotEmpty) AppImage(b.image, fit: BoxFit.cover, background: Colors.transparent),
                      if (b.title.isNotEmpty)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
                              ),
                            ),
                            child: Row(children: [
                              Expanded(
                                child: Text(b.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Colors.white, fontSize: h > 200 ? 24 : 18, fontWeight: FontWeight.w900)),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                                child: Text(b.cta, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.lightText)),
                              ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          widget.banners.length,
          (i) => AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _i ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == _i ? context.cs.primary : context.cs.outline, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      ),
    ]);
  }
}

class _CategoryStrip extends StatelessWidget {
  final List<Category> categories;
  const _CategoryStrip(this.categories);
  @override
  Widget build(BuildContext context) => Column(children: [
        SectionHeader('Categories', onSeeAll: () => MainShell.of(context)?.goTo(ShellTab.categories)),
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final c = categories[i];
              return InkWell(
                borderRadius: BorderRadius.circular(2),
                onTap: () => context.push(ProductListScreen(query: ProductQuery(title: c.name, categoryId: c.id))),
                child: SizedBox(
                  width: 72,
                  child: Column(children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(color: c.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(2)),
                      child: Icon(c.icon, color: c.color, size: 28),
                    ),
                    const SizedBox(height: 6),
                    Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500)),
                  ]),
                ),
              );
            },
          ),
        ),
      ]);
}

class _QuickLinks extends StatelessWidget {
  final bool multi;
  const _QuickLinks({required this.multi});
  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.bolt_rounded, 'Flash Deals', AppColors.accent, () => context.push(const FlashSalesScreen())),
      (Icons.confirmation_number_outlined, 'Coupons', AppColors.danger, () => context.push(const CouponsScreen())),
      (Icons.local_offer_outlined, 'Best Deals', AppColors.success,
          () => context.push(const ProductListScreen(query: ProductQuery(title: 'Best Deals', onlyDeals: true), initialSort: SortOption.discount))),
      (Icons.verified_outlined, 'Brands', AppColors.info, () => context.push(const BrandsScreen())),
      (Icons.local_shipping_outlined, 'Track Order', const Color(0xFF7A5AF8), () => context.push(const TrackOrderScreen())),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Row(
            children: [
              for (final it in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(2),
                    onTap: it.$4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: it.$3.withValues(alpha: 0.12), shape: BoxShape.circle),
                          child: Icon(it.$1, color: it.$3, size: 22),
                        ),
                        const SizedBox(height: 6),
                        Text(it.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlashSection extends StatelessWidget {
  final FlashSale sale;
  final List<Product> products;
  const _FlashSection(this.sale, this.products);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Container(
          decoration: BoxDecoration(gradient: sale.gradient, borderRadius: BorderRadius.circular(2)),
          padding: const EdgeInsets.only(top: 14, bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                const Icon(Icons.bolt_rounded, color: Colors.white, size: 26),
                const SizedBox(width: 4),
                const Flexible(
                  child: Text('Flash Sale',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 10),
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Countdown(endsAt: sale.endsAt, light: true, size: 12),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => context.push(FlashSaleScreen(sale: sale)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('All', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Icon(Icons.chevron_right, color: Colors.white),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: products.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => FlashProductCard(products[i]),
              ),
            ),
          ]),
        ),
      );
}

class FlashProductCard extends StatelessWidget {
  final Product p;
  final double width;
  const FlashProductCard(this.p, {super.key, this.width = 138});
  @override
  Widget build(BuildContext context) {
    final f = p.flash;
    final ratio = f == null || f.totalStock == 0 ? 0.0 : f.sold / f.totalStock;
    return SizedBox(
      width: width,
      child: Material(
        color: context.cs.surface,
        borderRadius: BorderRadius.circular(2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(ProductDetailScreen(product: p)),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Stack(children: [
                  Positioned.fill(child: AppImage(p.thumbnail, radius: 10, fit: BoxFit.contain, padding: const EdgeInsets.all(4))),
                  Positioned(left: 4, top: 4, child: DiscountBadge(p.activeDiscount, flash: true)),
                ]),
              ),
              const SizedBox(height: 6),
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              PriceRow(price: p.salePrice, original: p.price, fontSize: 14),
              if (f != null && f.totalStock > 0) ...[
              const SizedBox(height: 6),
              Stack(children: [
                Container(height: 14, decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(2))),
                FractionallySizedBox(
                  widthFactor: ratio.clamp(0.08, 1.0),
                  child: Container(height: 14, decoration: BoxDecoration(gradient: AppColors.saleGradient, borderRadius: BorderRadius.circular(2))),
                ),
                Positioned.fill(
                  child: Center(
                    child: Text(ratio > 0.8 ? 'Almost gone!' : '${f.sold} sold',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: ratio > 0.45 ? Colors.white : AppColors.accent)),
                  ),
                ),
              ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class StoreMiniCard extends StatelessWidget {
  final Vendor v;
  const StoreMiniCard(this.v, {super.key});
  @override
  Widget build(BuildContext context) {
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    return SizedBox(
      width: 170,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(StoreDetailScreen(vendor: v)),
          child: Column(children: [
            SizedBox(
              height: 64,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [v.color, Color.lerp(v.color, Colors.black, 0.3)!]))),
                Opacity(opacity: 0.35, child: AppImage(v.banner, background: Colors.transparent)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -22),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(2)),
                  child: VendorLogo(v, size: 42),
                ),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (v.verified) const Padding(padding: EdgeInsets.only(left: 3), child: Icon(Icons.verified, size: 14, color: AppColors.info)),
                ]),
                const SizedBox(height: 2),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  RatingInline(v.rating, size: 11),
                  Flexible(child: Text('  ·  ${v.productCount} items', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(fontSize: 11))),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                  height: 30,
                  child: following
                      ? OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(96, 30), padding: const EdgeInsets.symmetric(horizontal: 12)),
                          onPressed: () => context.read<AccountProvider>().toggleFollow(v.id),
                          child: const Text('Following', style: TextStyle(fontSize: 12)),
                        )
                      : FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(96, 30), padding: const EdgeInsets.symmetric(horizontal: 12)),
                          onPressed: () => context.read<AccountProvider>().toggleFollow(v.id),
                          child: const Text('Follow', style: TextStyle(fontSize: 12)),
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

class _CouponStrip extends StatelessWidget {
  final Coupon coupon;
  const _CouponStrip(this.coupon);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Material(
          borderRadius: BorderRadius.circular(2),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(const CouponsScreen()),
            child: Ink(
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1D2939), Color(0xFF344054)])),
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.card_giftcard_rounded, color: AppColors.star, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(coupon.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('New here? Use it at checkout.', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
                  ]),
                ),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: coupon.code));
                    context.snack('Code ${coupon.code} copied');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.star, width: 1.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(coupon.code, style: const TextStyle(color: AppColors.star, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}
