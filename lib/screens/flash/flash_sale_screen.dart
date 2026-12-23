import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../state/product_feed.dart';
import '../../widgets/products.dart';
import '../../widgets/add_to_cart_sheet.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';
import '../../widgets/app_header.dart';

/// All flash sales: live now and upcoming. While it is open it asks the
/// server again every minute, when the app comes back to the front and on
/// pull-down, so a sale the store adds appears and an ended one goes.
class FlashSalesScreen extends StatefulWidget {
  const FlashSalesScreen({super.key});
  @override
  State<FlashSalesScreen> createState() => _FlashSalesScreenState();
}

class _FlashSalesScreenState extends State<FlashSalesScreen>
    with WidgetsBindingObserver {
  static const _every = Duration(minutes: 1);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    _timer = Timer.periodic(_every, (_) => _refresh(force: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _timer?.cancel();
      _timer = Timer.periodic(_every, (_) => _refresh(force: true));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _timer?.cancel(); // nothing is asked for in the background
    }
  }

  Future<void> _refresh({bool force = false}) async {
    if (!mounted) return;
    await context.read<CatalogProvider>().refreshFlashSales(force: force);
  }

  @override
  Widget build(BuildContext context) {
    final sales = context
        .watch<CatalogProvider>()
        .c
        .flashSales
        .where((s) => s.endsAt.isAfter(DateTime.now()))
        .toList();
    return Scaffold(
      appBar: AppHeader(title: const Text('Flash Sales')),
      body: RefreshIndicator(
        onRefresh: () => _refresh(force: true),
        child: sales.isEmpty
            ? ListView(
                children: const [
                  SizedBox(
                    height: 420,
                    child: EmptyState(
                      icon: Icons.bolt_rounded,
                      title: 'No flash sales right now',
                      message: 'New sales show up here as soon as they start.',
                    ),
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                children: [
                  for (final s in sales)
                    Padding(
                      key: ValueKey(s.id),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _SaleCard(s),
                    ),
                ],
              ),
      ),
    );
  }
}

/// A sale: its name, the countdown and a few of its products.
class _SaleCard extends StatelessWidget {
  final FlashSale s;
  const _SaleCard(this.s);
  @override
  Widget build(BuildContext context) {
    final products = context.read<CatalogProvider>().flashProducts(s);
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(FlashSaleScreen(sale: s)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.banner.isNotEmpty) _SaleBanner(s),
          _SaleBar(s),
          if (products.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: i < products.length
                            ? AspectRatio(
                                aspectRatio: ImageShapes.product,
                                child: AppImage(
                                  products[i].thumbnail,
                                  radius: 4,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The sale's banner at its own shape, so nothing is cut off; gone if it
/// can't load.
class _SaleBanner extends StatelessWidget {
  final FlashSale s;
  const _SaleBanner(this.s);
  @override
  Widget build(BuildContext context) => Image.network(
    s.banner,
    width: double.infinity,
    fit: BoxFit.fitWidth,
    cacheWidth: (context.width * MediaQuery.devicePixelRatioOf(context)).ceil(),
    gaplessPlayback: true,
    loadingBuilder: (_, child, progress) => progress == null
        ? child
        : const AspectRatio(aspectRatio: 1600 / 600, child: ImageSkeleton()),
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// The sale's name and how long it has left, on the header gradient.
class _SaleBar extends StatelessWidget {
  final FlashSale s;
  const _SaleBar(this.s);
  @override
  Widget build(BuildContext context) {
    final on = AppColors.store.onHeader;
    final upcoming = s.upcoming;
    return Container(
      decoration: BoxDecoration(gradient: AppColors.headerGradient),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          Icon(
            upcoming ? Icons.schedule : Icons.bolt_rounded,
            color: on,
            size: 24,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: on,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  s.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: on.withValues(alpha: 0.85),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                upcoming ? 'Starts in' : 'Ends in',
                style: TextStyle(
                  color: on.withValues(alpha: 0.85),
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 2),
              Countdown(
                endsAt: upcoming ? s.startsAt : s.endsAt,
                light: true,
                size: 12,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FlashSaleScreen extends StatefulWidget {
  final FlashSale sale;
  const FlashSaleScreen({super.key, required this.sale});
  @override
  State<FlashSaleScreen> createState() => _FlashSaleScreenState();
}

class _FlashSaleScreenState extends State<FlashSaleScreen> {
  late final ProductFeed _feed;

  @override
  void initState() {
    super.initState();
    final cat = context.read<CatalogProvider>();
    final query = ProductQuery(
      title: widget.sale.title,
      flashSaleId: widget.sale.id,
    );
    _feed = ProductFeed(
      (page) => cat.listing(
        query,
        const ProductFilter(),
        SortOption.newest,
        page: page,
      ),
    );
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final upcoming = sale.upcoming;
    return Scaffold(
      appBar: AppHeader(title: const Text('Flash Sale')),
      body: FeedScroll(
        feed: _feed,
        builder: (context) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  // the sale's banner, with its countdown attached below
                  child: Column(
                    children: [
                      if (sale.banner.isNotEmpty) _SaleBanner(sale),
                      _SaleBar(sale),
                    ],
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverList.separated(
                itemCount: _feed.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) =>
                    _FlashRow(_feed.items[i], upcoming: upcoming),
              ),
            ),
            if (_feed.error != null)
              SliverToBoxAdapter(child: FeedError(_feed))
            else if (_feed.hasMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: PageLoader(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FlashRow extends StatelessWidget {
  final Product p;
  final bool upcoming;
  const _FlashRow(this.p, {required this.upcoming});
  @override
  Widget build(BuildContext context) {
    final f = p.flash;
    final ratio = f == null || f.totalStock == 0 ? 0.0 : f.sold / f.totalStock;
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push(ProductDetailScreen(product: p)),
      child: Row(
        children: [
          Stack(
            children: [
              AppImage(
                p.thumbnail,
                width: 100 * ImageShapes.product,
                height: 100,
                radius: 12,
                fit: BoxFit.cover,
              ),
              if (p.hasDiscount)
                Positioned(
                  left: 4,
                  top: 4,
                  child: DiscountBadge(p.activeDiscount, flash: true),
                ),
            ],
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
                const SizedBox(height: 6),
                PriceRow(price: p.salePrice, original: p.price, fontSize: 17),
                const SizedBox(height: 8),
                // the store doesn't cap flash-sale stock: no "claimed" bar
                if (f != null && f.totalStock > 0)
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 8,
                            color: AppColors.sale,
                            backgroundColor: AppColors.sale.withValues(
                              alpha: 0.15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${f.totalStock - f.sold} left',
                        style: context.tt.bodySmall?.copyWith(
                          color: AppColors.sale,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          upcoming
              ? OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => context.snack(
                    'Reminder set. We will notify you when the sale starts.',
                  ),
                  child: const Text('Remind'),
                )
              : FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    backgroundBuilder: plainButton,
                    backgroundColor: AppColors.sale,
                  ),
                  onPressed: p.inStock
                      ? () => showAddToCartSheet(context, p)
                      : null,
                  child: const Text('Grab'),
                ),
        ],
      ),
    );
  }
}
