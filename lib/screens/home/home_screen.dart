import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/home_skeleton.dart';
import '../../widgets/product_card.dart';
import '../blog/blog_screen.dart';
import '../brand/brands_screen.dart';
import '../flash/flash_sale_screen.dart';
import '../main_shell.dart';
import '../product/product_detail_screen.dart';
import '../shop/product_list_screen.dart';
import '../store/store_detail_screen.dart';
import '../../widgets/app_header.dart';
import '../store/stores_screen.dart';
import '../../data/catalog.dart';

/// Opens what a slide or ad links to on the website (product, category, brand, store,
/// flash sale, shop); a link the app doesn't know opens a search for the slide's title.
void openBanner(BuildContext context, PromoBanner b) {
  final c = context.read<CatalogProvider>().c;
  final v = b.value;
  bool match(int id, String slug) => slug == v || '$id' == v;
  void search() => context.push(
    ProductListScreen(
      query: ProductQuery(
        title: v.isEmpty ? b.title : v,
        text: v.isEmpty ? null : v,
      ),
    ),
  );

  switch (b.action) {
    case BannerAction.product:
      context.read<CatalogProvider>().find(v).then((p) {
        if (!context.mounted) return;
        p != null ? context.push(ProductDetailScreen(product: p)) : search();
      });
    case BannerAction.flashSale:
      final f = c.flashSales.where((f) => match(f.id, f.slug)).firstOrNull;
      f != null
          ? context.push(FlashSaleScreen(sale: f))
          : context.push(const FlashSalesScreen());
    case BannerAction.category:
      final cat = c.categoryById.values
          .where((x) => match(x.id, x.slug))
          .firstOrNull;
      cat != null
          ? context.push(
              ProductListScreen(
                query: ProductQuery(title: cat.name, categoryId: cat.id),
              ),
            )
          : search();
    case BannerAction.vendor:
      final s = c.vendors.where((x) => match(x.id, x.slug)).firstOrNull;
      s != null ? context.push(StoreDetailScreen(vendor: s)) : search();
    case BannerAction.brand:
      final br = c.brands.where((x) => match(x.id, x.slug)).firstOrNull;
      br != null
          ? context.push(
              ProductListScreen(
                query: ProductQuery(title: br.name, brandId: br.id),
              ),
            )
          : search();
    case BannerAction.shop:
      context.push(
        ProductListScreen(
          query: ProductQuery(
            title: b.title.isEmpty ? 'All products' : b.title,
          ),
        ),
      );
    case BannerAction.search:
      search();
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    // the store has not answered yet: the page's shape, not a blank
    if (!cat.ready) {
      return const Scaffold(appBar: AppHeader(), body: HomeSkeleton());
    }
    final sections = cat.c.sections.isNotEmpty
        ? cat.c.sections
        : _defaultSections(cat, context.multiVendor);

    return Scaffold(
      appBar: const AppHeader(),
      body: RefreshIndicator(
        onRefresh: () => cat.load(),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          // build sections a bit before they come on screen
          scrollCacheExtent: const ScrollCacheExtent.pixels(800),
          padding: EdgeInsets.only(
            top: 12,
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: sections.length,
          itemBuilder: (context, i) => _section(context, cat, sections[i]),
        ),
      ),
    );
  }

  /// For a server that doesn't send its home sections.
  List<HomeSection> _defaultSections(CatalogProvider cat, bool multi) {
    final c = cat.c;
    final flash = cat.activeFlashSale;
    return [
      const HomeSection('main_slider'),
      HomeSection(
        'categories',
        title: 'Categories',
        ids: [for (final x in c.categories) x.id],
      ),
      if (flash != null)
        HomeSection(
          'flash_sale',
          title: 'Flash Sale',
          flashSaleId: flash.id,
          ids: flash.productIds,
        ),
      HomeSection(
        'products',
        title: 'New Arrivals',
        ids: [for (final x in cat.newArrivals.take(12)) x.id],
      ),
      if (multi)
        HomeSection(
          'vendors',
          title: 'Top Stores',
          ids: [for (final x in c.vendors) x.id],
        ),
      HomeSection(
        'brands',
        title: 'Top Brands',
        ids: [for (final x in c.brands.take(16)) x.id],
      ),
      HomeSection(
        'blogs',
        title: 'From the Blog',
        ids: [for (final x in c.blogs) x.id],
      ),
    ];
  }

  Widget _section(BuildContext context, CatalogProvider cat, HomeSection s) {
    final c = cat.c;
    const none = SizedBox.shrink();
    Widget titled(VoidCallback? onSeeAll, Widget child, {double top = 10}) =>
        Column(
          children: [
            SectionHeader(
              s.title,
              onSeeAll: onSeeAll,
              padding: EdgeInsets.fromLTRB(16, top, 8, 6),
            ),
            child,
          ],
        );
    Widget rail(double height, int count, Widget Function(int) item) =>
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => item(i),
          ),
        );

    switch (s.type) {
      case 'main_slider':
        return c.banners.isEmpty
            ? none
            : _BannerCarousel(
                c.banners,
                ratio:
                    c.slider?.aspectRatio ?? c.banners.first.aspectRatio ?? 2.4,
                ads: c.slider?.ads ?? const [],
              );
      case 'features':
        return _Features(s.features);
      case 'categories':
        final list = [for (final id in s.ids) ?c.category(id)];
        return list.isEmpty
            ? none
            : titled(
                () => MainShell.of(context)?.goTo(ShellTab.categories),
                _CategoryStrip(list),
                top: 0,
              );
      case 'flash_sale':
        final sale = c.flashSales
            .where((f) => f.id == s.flashSaleId)
            .firstOrNull;
        final products = cat.byIds(s.ids);
        return sale == null || products.isEmpty
            ? none
            : _FlashSection(sale, products, title: s.title);
      case 'products':
        final products = cat.byIds(s.ids);
        if (products.isEmpty) return none;
        return titled(
          () => context.push(
            ProductListScreen(
              query: s.categoryId != null
                  ? ProductQuery(title: s.title, categoryId: s.categoryId)
                  : ProductQuery(title: s.title, ids: s.ids),
            ),
          ),
          ProductCarousel(
            products,
            leading: s.banners.isEmpty ? null : s.banners.first,
          ),
        );
      case 'banners':
        return _Banners(s.banners);
      case 'masonry':
      case 'banner_grid':
        return _Masonry(s.banners);
      case 'vendors':
        final list = [
          for (final v in c.vendors)
            if (s.ids.contains(v.id)) v,
        ];
        return list.isEmpty
            ? none
            : titled(
                () => context.push(const StoresScreen()),
                rail(196, list.length, (i) => StoreMiniCard(list[i])),
              );
      case 'brands':
        final list = [for (final id in s.ids) ?c.brand(id)];
        return list.isEmpty
            ? none
            : titled(
                () => context.push(const BrandsScreen()),
                _BrandStrip(list),
              );
      case 'blogs':
        final list = [
          for (final b in c.blogs)
            if (s.ids.contains(b.id)) b,
        ];
        return list.isEmpty
            ? none
            : titled(
                () => context.push(const BlogScreen()),
                rail(
                  236,
                  list.length,
                  (i) => SizedBox(width: 260, child: BlogCard(list[i])),
                ),
              );
    }
    return none;
  }
}

/// The website's main slider: each slide shown whole, at the images' own shape
/// (width / height from the API), with the slider's ads underneath when it has them.
class _BannerCarousel extends StatefulWidget {
  final List<PromoBanner> banners;
  final double ratio;
  final List<PromoBanner> ads;
  const _BannerCarousel(
    this.banners, {
    required this.ratio,
    this.ads = const [],
  });
  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final _ctrl = PageController();
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_ctrl.hasClients || widget.banners.length < 2) return;
      final next = (_i + 1) % widget.banners.length;
      _ctrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Widget _tile(PromoBanner b) => Material(
    borderRadius: BorderRadius.circular(4),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openBanner(context, b),
      child: Ink(
        decoration: BoxDecoration(gradient: b.gradient),
        // the slide's own picture carries its text; a title only when there is no picture
        child: b.image.isNotEmpty
            ? AppImage(b.image, fit: BoxFit.cover)
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    b.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // wide screens: no taller than 320 px, the width follows the ratio
    final maxW = context.width - 32;
    final w = (320 * widget.ratio).clamp(0.0, maxW);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: w,
              child: AspectRatio(
                aspectRatio: widget.ratio,
                child: PageView.builder(
                  controller: _ctrl,
                  itemCount: widget.banners.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) => _tile(widget.banners[i]),
                ),
              ),
            ),
          ),
          if (widget.banners.length > 1) ...[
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
                  decoration: BoxDecoration(
                    color: i == _i ? context.cs.primary : context.cs.outline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
          if (widget.ads.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < widget.ads.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: widget.ads[i].aspectRatio ?? 1.25,
                      child: _tile(widget.ads[i]),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The website's masonry banner blocks: the big banner across the width, then each wide
/// banner on its own row and the small ones two by two, every one at its own shape.
class _Masonry extends StatelessWidget {
  final List<PromoBanner> banners;
  const _Masonry(this.banners);

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    Widget tile(PromoBanner b) => AspectRatio(
      aspectRatio: b.aspectRatio ?? 2.4,
      child: Material(
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openBanner(context, b),
          child: AppImage(b.image, fit: BoxFit.cover),
        ),
      ),
    );

    final rows = <Widget>[];
    for (var i = 0; i < banners.length; i++) {
      final b = banners[i];
      final next = i + 1 < banners.length ? banners[i + 1] : null;
      final small = i > 0 && (b.aspectRatio ?? 2.4) < 2;
      if (small && next != null && (next.aspectRatio ?? 2.4) < 2) {
        // two small banners side by side, the same height
        rows.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: tile(b)),
              const SizedBox(width: _gap),
              Expanded(child: tile(next)),
            ],
          ),
        );
        i++;
      } else {
        rows.add(tile(b));
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: _gap),
            r,
          ],
        ],
      ),
    );
  }
}

/// The website's banner rows: one fills the width, several scroll sideways.
class _Banners extends StatelessWidget {
  final List<PromoBanner> banners;
  const _Banners(this.banners);

  @override
  Widget build(BuildContext context) {
    final full = context.width - 32;
    final width = banners.length == 1 ? full : full * 0.82;

    Widget tile(PromoBanner b) => SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: b.aspectRatio ?? 2.4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: InkWell(
            onTap: () => openBanner(context, b),
            child: AppImage(b.image, fit: BoxFit.cover),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final (i, b) in banners.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              tile(b),
            ],
          ],
        ),
      ),
    );
  }
}

/// Free delivery, secure payment… (the website's feature section).
class _Features extends StatelessWidget {
  final List<(String, String)> items;
  const _Features(this.items);

  static const _icons = [
    Icons.local_shipping_outlined,
    Icons.lock_outline,
    Icons.assignment_return_outlined,
    Icons.support_agent_outlined,
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, f) in items.indexed)
            Container(
              width: (box.maxWidth - 8) / 2,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.cs.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: context.cs.outline),
              ),
              child: Row(
                children: [
                  Icon(
                    _icons[i % _icons.length],
                    color: context.cs.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          f.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.bodySmall?.copyWith(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _CategoryStrip extends StatelessWidget {
  final List<Category> categories;
  const _CategoryStrip(this.categories);
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 88,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: categories.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) {
        final c = categories[i];
        return InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => context.push(
            ProductListScreen(
              query: ProductQuery(title: c.name, categoryId: c.id),
            ),
          ),
          child: SizedBox(
            width: 72,
            child: Column(
              children: [
                CategoryImage(c, size: 62),
                const SizedBox(height: 6),
                Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _BrandStrip extends StatelessWidget {
  final List<Brand> brands;
  const _BrandStrip(this.brands);
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 96,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: brands.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, i) {
        final b = brands[i];
        return InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => context.push(
            ProductListScreen(
              query: ProductQuery(title: b.name, brandId: b.id),
            ),
          ),
          child: SizedBox(
            width: 70,
            child: Column(
              children: [
                BrandImage(b, size: 58),
                const SizedBox(height: 6),
                Text(
                  b.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _FlashSection extends StatelessWidget {
  final FlashSale sale;
  final List<Product> products;
  final String title;
  const _FlashSection(this.sale, this.products, {this.title = 'Flash Sale'});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Container(
      decoration: BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(
                  Icons.bolt_rounded,
                  color: AppColors.store.onHeader,
                  size: 26,
                ),
                const SizedBox(width: 4),
                Flexible(
                  flex: 3,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.store.onHeader,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Countdown(
                      endsAt: sale.endsAt,
                      light: true,
                      size: 12,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => context.push(FlashSaleScreen(sale: sale)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'All',
                        style: TextStyle(
                          color: AppColors.store.onHeader,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: AppColors.store.onHeader,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            // the picture at the product image shape, then name, price and the sold bar
            height:
                (138 - 16) / ImageShapes.product +
                16 +
                (products.any((p) => (p.flash?.totalStock ?? 0) > 0)
                        ? 72
                        : 52) *
                    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => FlashProductCard(products[i]),
            ),
          ),
        ],
      ),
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
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(ProductDetailScreen(product: p)),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: AspectRatio(
                    aspectRatio: ImageShapes.product,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: AppImage(
                            p.thumbnail,
                            radius: 10,
                            fit: BoxFit.cover,
                            background: context.cs.surface,
                          ),
                        ),
                        Positioned(
                          left: 4,
                          top: 4,
                          child: DiscountBadge(p.activeDiscount, flash: true),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                PriceRow(price: p.salePrice, original: p.price, fontSize: 14),
                if (f != null && f.totalStock > 0) ...[
                  const SizedBox(height: 6),
                  Stack(
                    children: [
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.sale.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: ratio.clamp(0.08, 1.0),
                        child: Container(
                          height: 14,
                          decoration: BoxDecoration(
                            gradient: AppColors.saleGradient,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Center(
                          child: Text(
                            ratio > 0.8 ? 'Almost gone!' : '${f.sold} sold',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: ratio > 0.45
                                  ? Colors.white
                                  : AppColors.sale,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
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
          child: Column(
            children: [
              SizedBox(
                height: 64,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            v.color,
                            Color.lerp(v.color, Colors.black, 0.3)!,
                          ],
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: 0.35,
                      child: AppImage(v.banner, background: Colors.transparent),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -22),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: context.cs.surface,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: VendorLogo(v, size: 42),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            v.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (v.verified)
                          const Padding(
                            padding: EdgeInsets.only(left: 3),
                            child: Icon(
                              Icons.verified,
                              size: 14,
                              color: AppColors.info,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RatingInline(v.rating, size: 11),
                        Flexible(
                          child: Text(
                            '  ·  ${v.productCount} items',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 30,
                      child: following
                          ? OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(96, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: () => context
                                  .read<AccountProvider>()
                                  .toggleFollow(v.id),
                              child: const Text(
                                'Following',
                                style: TextStyle(fontSize: 12),
                              ),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(96, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: () => context
                                  .read<AccountProvider>()
                                  .toggleFollow(v.id),
                              child: const Text(
                                'Follow',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
