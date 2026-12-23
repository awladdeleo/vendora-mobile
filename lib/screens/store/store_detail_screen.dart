import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/product_feed.dart';
import '../../widgets/products.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../chat/chat_screen.dart';
import '../coupons/coupons_screen.dart';
import '../shop/product_list_screen.dart';
import '../../widgets/app_header.dart';

/// The one gap of the store's page: at the sides and between its parts.
const _gap = 12.0;
const _grid = EdgeInsets.fromLTRB(_gap, 0, _gap, _gap);

class StoreDetailScreen extends StatelessWidget {
  final Vendor vendor;
  const StoreDetailScreen({super.key, required this.vendor});

  @override
  Widget build(BuildContext context) {
    final v = vendor;
    final cs = context.cs;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: const AppHeader(),
        body: PullRefresh(
          nested: true,
          onRefresh: () => context.read<CatalogProvider>().load(),
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(child: _StoreHeader(v)),
              // only the tabs stay on screen while the page scrolls
              SliverAppBar(
                automaticallyImplyLeading: false,
                pinned: true,
                primary: false,
                toolbarHeight: 0,
                backgroundColor: cs.surface,
                surfaceTintColor: Colors.transparent,
                shape: Border(bottom: BorderSide(color: cs.outlineVariant)),
                bottom: TabBar(
                  labelColor: cs.primary,
                  unselectedLabelColor: cs.onSurfaceVariant,
                  indicatorColor: cs.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: const [
                    Tab(height: 44, text: 'Home'),
                    Tab(height: 44, text: 'Products'),
                    Tab(height: 44, text: 'Categories'),
                    Tab(height: 44, text: 'About'),
                  ],
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _StoreHome(v),
                _StoreProducts(v),
                _StoreCategories(v),
                _StoreAbout(v),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The banner in full colour with the logo over its edge, then the store's
/// name, figures and the follow and chat buttons.
class _StoreHeader extends StatelessWidget {
  final Vendor v;
  const _StoreHeader(this.v);

  static const _banner = 136.0;
  static const _logo = 72.0;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    return ColoredBox(
      color: cs.surface,
      child: Stack(
        children: [
          SizedBox(
            height: _banner,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [v.color, Color.lerp(v.color, Colors.black, 0.45)!],
                ),
              ),
              child: v.banner.isEmpty
                  ? null
                  : AppImage(v.banner, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_gap, _banner - 28, _gap, _gap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: softShadow(context),
                  ),
                  child: VendorLogo(v, size: _logo),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        v.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (v.verified)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.verified,
                          color: AppColors.info,
                          size: 19,
                        ),
                      ),
                  ],
                ),
                if (v.tagline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    v.tagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
                if (v.location.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          v.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: _gap),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _Figure(
                          v.reviewCount == 0
                              ? 'New'
                              : v.rating.toStringAsFixed(1),
                          'Rating',
                          star: v.reviewCount > 0,
                        ),
                        VerticalDivider(width: 1, color: cs.outlineVariant),
                        _Figure(compactNumber(v.reviewCount), 'Reviews'),
                        VerticalDivider(width: 1, color: cs.outlineVariant),
                        _Figure(compactNumber(v.productCount), 'Products'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _followButton(context, following)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        onPressed: () => _chat(context),
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Chat'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _followButton(BuildContext context, bool following) {
    void toggle() {
      final now = context.read<AccountProvider>().toggleFollow(v.id);
      context.snack(
        now ? 'You are now following ${v.name}' : 'Unfollowed ${v.name}',
      );
    }

    return following
        ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: toggle,
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Following'),
          )
        : FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: toggle,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Follow'),
          );
  }

  Future<void> _chat(BuildContext context) async {
    if (await ensureLoggedIn(
          context,
          reason: 'Sign in to chat with ${v.name}.',
        ) &&
        context.mounted) {
      context.push(ChatScreen(vendor: v));
    }
  }
}

/// A number with its name below it.
class _Figure extends StatelessWidget {
  final String value;
  final String label;
  final bool star;
  const _Figure(this.value, this.label, {this.star = false});
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (star)
              const Padding(
                padding: EdgeInsets.only(right: 3),
                child: Icon(Icons.star, color: AppColors.star, size: 18),
              ),
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: context.tt.bodySmall),
      ],
    ),
  );
}

class _StoreHome extends StatelessWidget {
  final Vendor v;
  const _StoreHome(this.v);

  static const _newest = 8;

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final coupons = cat.c.coupons
        .where((c) => c.vendorId == v.id && c.expiresAt.isAfter(DateTime.now()))
        .toList();
    return CustomScrollView(
      slivers: [
        if (coupons.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(_gap, _gap, _gap, 0),
            sliver: SliverList.separated(
              itemCount: coupons.length,
              separatorBuilder: (_, _) => const SizedBox(height: _gap),
              itemBuilder: (_, i) => CouponTicket(coupons[i]),
            ),
          ),
        SliverToBoxAdapter(
          child: SectionHeader(
            'New in store',
            padding: const EdgeInsets.all(_gap),
            onSeeAll: v.productCount > _newest
                ? () => DefaultTabController.of(context).animateTo(1)
                : null,
          ),
        ),
        FutureBuilder<List<Product>>(
          future: cat.shelf({
            'vendor': v.id,
            'sort': 'latest',
          }, perPage: _newest),
          builder: (context, snap) => snap.hasData
              ? snap.data!.isEmpty
                    ? const SliverToBoxAdapter(
                        child: SizedBox(
                          height: 260,
                          child: EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'No products yet',
                            message: 'This store has not added any products.',
                          ),
                        ),
                      )
                    : SliverProductGrid(snap.data!, padding: _grid)
              : SliverToBoxAdapter(
                  child: snap.hasError
                      ? null
                      : const Padding(
                          padding: EdgeInsets.symmetric(horizontal: _gap),
                          child: PageLoader(),
                        ),
                ),
        ),
      ],
    );
  }
}

/// The categories this store sells in, as picture tiles.
class _StoreCategories extends StatelessWidget {
  final Vendor v;
  const _StoreCategories(this.v);
  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    return FutureBuilder<ProductFacets>(
      future: cat.facets(ProductQuery(title: v.name, vendorId: v.id)),
      builder: (context, snap) {
        if (!snap.hasData) {
          return snap.hasError
              ? const SizedBox.shrink()
              : const Padding(
                  padding: EdgeInsets.all(_gap),
                  child: PageLoader(),
                );
        }
        final all = snap.data!.categoryIds
            .map(cat.c.category)
            .whereType<Category>()
            .toList();
        final subs = all.where((c) => c.parentId != null).toList();
        final categories = subs.isEmpty ? all : subs;
        return GridView.builder(
          padding: const EdgeInsets.all(_gap),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 140,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 136,
          ),
          itemCount: categories.length,
          itemBuilder: (_, i) {
            final c = categories[i];
            return AppCard(
              padding: const EdgeInsets.all(8),
              onTap: () => context.push(
                ProductListScreen(
                  query: ProductQuery(
                    title: '${v.name} · ${c.name}',
                    vendorId: v.id,
                    categoryId: c.id,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: AppImage(
                      c.image,
                      width: double.infinity,
                      radius: 4,
                      fit: BoxFit.contain,
                      background: context.cs.surface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StoreAbout extends StatelessWidget {
  final Vendor v;
  const _StoreAbout(this.v);
  @override
  Widget build(BuildContext context) {
    final facts = [
      if (v.location.isNotEmpty)
        (Icons.location_on_outlined, 'Location', v.location),
      (Icons.calendar_today_outlined, 'Joined', fmtDate(v.joined)),
      (Icons.inventory_2_outlined, 'Products', '${v.productCount}'),
      (Icons.reviews_outlined, 'Reviews', '${v.reviewCount}'),
    ];
    return ListView(
      padding: const EdgeInsets.all(_gap),
      children: [
        if (v.description.isNotEmpty) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'About ${v.name}',
                  style: context.tt.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(v.description, style: const TextStyle(height: 1.6)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, (icon, label, value)) in facts.indexed) ...[
                if (i > 0) Divider(height: 1, color: context.cs.outlineVariant),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: context.cs.primary),
                      const SizedBox(width: 12),
                      Text(
                        label,
                        style: TextStyle(color: context.cs.onSurfaceVariant),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Everything the store sells, read from the server as it is scrolled.
class _StoreProducts extends StatefulWidget {
  final Vendor v;
  const _StoreProducts(this.v);
  @override
  State<_StoreProducts> createState() => _StoreProductsState();
}

class _StoreProductsState extends State<_StoreProducts>
    with AutomaticKeepAliveClientMixin {
  late final ProductQuery _query = ProductQuery(
    title: widget.v.name,
    vendorId: widget.v.id,
  );
  late ProductFeed _feed;
  Catalog? _catalog;

  ProductFeed _newFeed() {
    final cat = context.read<CatalogProvider>();
    return ProductFeed(
      (page) => cat.listing(
        _query,
        const ProductFilter(),
        SortOption.newest,
        page: page,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _catalog = context.read<CatalogProvider>().data;
    _feed = _newFeed();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the store was reloaded (pull-down): its products start over
    final data = context.watch<CatalogProvider>().data;
    if (!identical(data, _catalog)) {
      _catalog = data;
      _feed.dispose();
      _feed = _newFeed();
    }
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  // switching tabs keeps what was already loaded
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FeedScroll(
      feed: _feed,
      builder: (context) => CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(_gap),
              child: Row(
                children: [
                  Text(
                    _feed.firstLoad ? '' : '${_feed.total} products',
                    style: context.tt.bodySmall,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    // only as tall as its text, so the gaps stay even
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () =>
                        context.push(ProductListScreen(query: _query)),
                    icon: const Icon(Icons.tune, size: 18),
                    label: const Text('Sort & filter'),
                  ),
                ],
              ),
            ),
          ),
          SliverProductGrid(_feed.items, padding: _grid),
          if (_feed.error != null)
            SliverToBoxAdapter(child: FeedError(_feed))
          else if (_feed.hasMore)
            const SliverToBoxAdapter(
              child: Padding(padding: _grid, child: PageLoader()),
            ),
        ],
      ),
    );
  }
}
