import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../state/product_feed.dart';
import '../../widgets/products.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/paged.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../home/home_screen.dart' show openBanner;
import '../main_shell.dart';

export '../../state/catalog_provider.dart' show ProductQuery, SortOption;

/// The one gap of the product list and its filter sheet: at the sides and
/// between everything on them.
const _gap = 12.0;

class ProductListScreen extends StatefulWidget {
  final ProductQuery query;
  final SortOption initialSort;
  final Widget? header;
  const ProductListScreen({
    super.key,
    required this.query,
    this.initialSort = SortOption.relevance,
    this.header,
  });
  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late SortOption _sort = widget.initialSort;
  ProductFilter _filter = const ProductFilter();
  bool _grid = true;

  /// The products, 10 at a time from the server.
  ProductFeed? _feed;
  Catalog? _catalog;

  ProductFeed _newFeed() {
    final cat = context.read<CatalogProvider>();
    final filter = _filter;
    final sort = _sort;
    return ProductFeed(
      (page) => cat.listing(widget.query, filter, sort, page: page),
    );
  }

  void _show({ProductFilter? filter, SortOption? sort}) => setState(() {
    _filter = filter ?? _filter;
    _sort = sort ?? _sort;
    _feed?.dispose();
    _feed = _newFeed();
  });

  /// Pull-down: the list from the first page again.
  Future<void> _restart() async {
    _show();
    await _feed!.loadMore();
  }

  @override
  void dispose() {
    _feed?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    // the store was reloaded: start the list over
    if (!identical(_catalog, cat.data)) {
      _catalog = cat.data;
      _feed?.dispose();
      _feed = _newFeed();
    }
    final feed = _feed!;
    return ListenableBuilder(
      listenable: feed,
      builder: (context, _) => _page(context, cat, feed),
    );
  }

  Widget _page(BuildContext context, CatalogProvider cat, ProductFeed feed) {
    final items = feed.items;
    final topCat = widget.query.categoryId == null
        ? null
        : cat.c.category(widget.query.categoryId!);
    final subs = (topCat != null && topCat.parentId == null)
        ? topCat.children
        : const <Category>[];
    final columns = context.width >= 900 ? 4 : (context.width >= 600 ? 3 : 2);
    final banner = _banner(cat);

    return Scaffold(
      // on the Shop tab the header has no back arrow; pushed pages show one
      // opened over the tabs (a category, a brand…): the bottom bar stays
      extendBody: true,
      bottomNavigationBar:
          (ModalRoute.of(context)?.canPop ?? false) &&
              MainShell.current != null &&
              context.width < 900
          ? ShellBottomBar(
              tab: widget.query.categoryId != null
                  ? ShellTab.categories
                  : ShellTab.shop,
            )
          : null,
      appBar: AppHeader(
        key: ValueKey('${_filter.activeCount}-$_sort-$_grid'),
        title: HeaderTitle(widget.query.title),
        actions: [
          IconButton(
            tooltip: _grid ? 'List view' : 'Grid view',
            icon: Icon(
              _grid ? Icons.view_agenda_outlined : Icons.grid_view_outlined,
            ),
            onPressed: () => setState(() => _grid = !_grid),
          ),
        ],
      ),
      body: Column(
        children: [
          _SortBar(
            count: feed.firstLoad ? null : feed.total,
            sort: _sort,
            filters: _filter.activeCount,
            onSort: (v) => _show(sort: v),
            onFilter: _openFilter,
          ),
          Expanded(
            child: FeedScroll(
              feed: feed,
              builder: (context) => PullRefresh(
                onRefresh: _restart,
                child: CustomScrollView(
                  key: ObjectKey(feed),
                  slivers: [
                    if (widget.header != null)
                      SliverToBoxAdapter(child: widget.header),
                    if (banner != null) SliverToBoxAdapter(child: banner),
                    if (subs.isNotEmpty)
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 36 + _gap + (banner == null ? _gap : 0),
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsets.fromLTRB(
                              _gap,
                              banner == null ? _gap : 0,
                              _gap,
                              _gap,
                            ),
                            children: [
                              _chip(
                                'All',
                                _filter.subCategoryId == null,
                                () => _show(
                                  filter: _filter.copyWith(clearSub: true),
                                ),
                              ),
                              for (final s in subs)
                                _chip(
                                  s.name,
                                  _filter.subCategoryId == s.id,
                                  () => _show(
                                    filter: _filter.copyWith(
                                      subCategoryId: s.id,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    // nothing above the products to keep them off the header
                    if (widget.header == null && banner == null && subs.isEmpty)
                      const SliverToBoxAdapter(child: SizedBox(height: _gap)),
                    if (items.isEmpty && feed.error != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: FeedError(feed),
                      )
                    else if (items.isEmpty && !feed.hasMore)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No products found',
                          message: _filter.activeCount > 0
                              ? 'Try removing some filters.'
                              : 'Try another search or category.',
                          actionLabel: _filter.activeCount > 0
                              ? 'Clear filters'
                              : null,
                          onAction: () => _show(filter: const ProductFilter()),
                        ),
                      )
                    else if (_grid)
                      SliverProductGrid(
                        items,
                        padding: const EdgeInsets.fromLTRB(_gap, 0, _gap, _gap),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(_gap, 0, _gap, _gap),
                        sliver: SliverList.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: _gap),
                          itemBuilder: (_, i) => ProductListTile(items[i]),
                        ),
                      ),
                    // placeholders for the next page while it comes
                    if (feed.error != null && items.isNotEmpty)
                      SliverToBoxAdapter(child: FeedError(feed))
                    else if (feed.hasMore && feed.error == null)
                      if (_grid)
                        SkeletonGrid(
                          count: feed.firstLoad ? columns * 3 : columns,
                          sliver: true,
                          padding: const EdgeInsets.fromLTRB(
                            _gap,
                            0,
                            _gap,
                            _gap,
                          ),
                        )
                      else
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            height: 180,
                            child: SkeletonList(
                              count: 2,
                              leading: 90,
                              padding: EdgeInsets.fromLTRB(_gap, 0, _gap, _gap),
                            ),
                          ),
                        ),
                    // room to scroll the last products above the floating bar
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: MediaQuery.paddingOf(context).bottom,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The banner on top, as on the website: a brand's own banner (else the default
  /// brand banner), a category's own banner (else the shop banner), the shop banner
  /// on the shop itself. None on searches, stores, flash sales and product lists.
  Widget? _banner(CatalogProvider cat) {
    final q = widget.query;
    final store = cat.store;
    String image = '';
    double ratio = ImageShapes.categoryBanner;
    PromoBanner? fallback;

    if (q.brandId != null) {
      image = cat.c.brand(q.brandId)?.banner ?? '';
      ratio = ImageShapes.brandBanner;
      fallback = store.brandBanner;
    } else if (q.text != null ||
        q.ids != null ||
        q.vendorId != null ||
        q.flashSaleId != null) {
      return null;
    } else {
      if (q.categoryId != null) {
        image = cat.c.category(q.categoryId!)?.banner ?? '';
      }
      fallback = store.shopBanner;
    }

    Widget box(double r, Widget child) => Padding(
      padding: const EdgeInsets.all(_gap),
      child: AspectRatio(
        aspectRatio: r,
        child: ClipRRect(borderRadius: BorderRadius.circular(4), child: child),
      ),
    );

    if (image.isNotEmpty) return box(ratio, AppImage(image, fit: BoxFit.cover));
    if (fallback == null) return null;
    final b = fallback;
    return box(
      b.aspectRatio ?? ratio,
      b.action == BannerAction.search && b.value.isEmpty
          ? AppImage(b.image, fit: BoxFit.cover)
          : InkWell(
              onTap: () => openBanner(context, b),
              child: AppImage(b.image, fit: BoxFit.cover),
            ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: _gap),
    child: Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? AppColors.headerGradient : null,
          color: selected ? null : context.cs.surface,
          border: selected ? null : Border.all(color: context.cs.outline),
          borderRadius: BorderRadius.circular(4),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? AppColors.store.onHeader
                      : context.cs.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openFilter() async {
    final facets = context.read<CatalogProvider>().facets(widget.query);
    final r = await showModalBottomSheet<ProductFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      clipBehavior: Clip.antiAlias,
      builder: (_) => FilterSheet(
        facets: facets,
        initial: _filter,
        showVendors: context.multiVendor && widget.query.vendorId == null,
      ),
    );
    if (r != null && mounted) _show(filter: r);
  }
}

/// Above the products: how many there are, then Sort (a menu right under
/// it) and Filter. Each shows in the theme colour while it changes the list.
class _SortBar extends StatelessWidget {
  final int? count;
  final SortOption sort;
  final int filters;
  final ValueChanged<SortOption> onSort;
  final VoidCallback onFilter;
  const _SortBar({
    required this.count,
    required this.sort,
    required this.filters,
    required this.onSort,
    required this.onFilter,
  });

  static const _icons = {
    SortOption.relevance: Icons.auto_awesome_outlined,
    SortOption.popular: Icons.local_fire_department_outlined,
    SortOption.newest: Icons.fiber_new_outlined,
    SortOption.priceLow: Icons.arrow_upward_rounded,
    SortOption.priceHigh: Icons.arrow_downward_rounded,
    SortOption.rating: Icons.star_outline_rounded,
    SortOption.discount: Icons.percent_rounded,
  };

  /// What the button says: short, so both buttons fit beside the count.
  static String _short(SortOption s) => switch (s) {
    SortOption.relevance => 'Sort',
    SortOption.popular => 'Popular',
    SortOption.newest => 'Newest',
    SortOption.priceLow => 'Low price',
    SortOption.priceHigh => 'High price',
    SortOption.rating => 'Top rated',
    SortOption.discount => 'Discount',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.cs.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _gap, vertical: 8),
      decoration: BoxDecoration(
        color: context.cs.surface,
        border: Border(bottom: BorderSide(color: context.cs.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              count == null ? '' : '$count products',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.bodySmall,
            ),
          ),
          PopupMenuButton<SortOption>(
            tooltip: 'Sort: ${sort.label}',
            initialValue: sort,
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            constraints: const BoxConstraints(minWidth: 220),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            color: context.cs.surface,
            onSelected: onSort,
            itemBuilder: (_) => [
              for (final s in SortOption.values)
                PopupMenuItem(
                  value: s,
                  height: 44,
                  padding: EdgeInsets.zero,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    color: s == sort ? p.withValues(alpha: 0.1) : null,
                    child: Row(
                      children: [
                        Icon(_icons[s], size: 18, color: p),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: s == sort ? p : null,
                              fontWeight: s == sort
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (s == sort) Icon(Icons.check, size: 18, color: p),
                      ],
                    ),
                  ),
                ),
            ],
            child: _BarButton(
              icon: Icons.swap_vert,
              label: _short(sort),
              active: sort != SortOption.relevance,
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: onFilter,
              child: _BarButton(
                icon: Icons.tune,
                label: filters > 0 ? 'Filter ($filters)' : 'Filter',
                active: filters > 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  const _BarButton({
    required this.icon,
    required this.label,
    required this.active,
  });
  @override
  Widget build(BuildContext context) {
    final color = active ? context.cs.primary : context.cs.onSurface;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? context.cs.primary.withValues(alpha: 0.08) : null,
        border: Border.all(
          color: active ? context.cs.primary : context.cs.outline,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class FilterSheet extends StatefulWidget {
  /// The price range, brands and stores of the list being filtered.
  final Future<ProductFacets> facets;
  final ProductFilter initial;
  final bool showVendors;
  const FilterSheet({
    super.key,
    required this.facets,
    required this.initial,
    required this.showVendors,
  });
  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late ProductFilter f = widget.initial;

  /// Long brand and store lists start short.
  static const _few = 8;
  bool _allBrands = false;
  bool _allVendors = false;

  @override
  Widget build(BuildContext context) => FutureBuilder<ProductFacets>(
    future: widget.facets,
    builder: (context, snap) =>
        _sheet(context, snap.data, failed: snap.hasError),
  );

  Widget _sheet(
    BuildContext context,
    ProductFacets? facets, {
    required bool failed,
  }) {
    final c = context.read<CatalogProvider>().c;
    final min = (facets?.priceMin ?? 0).floorToDouble();
    final max = (facets?.priceMax ?? 0).ceilToDouble();
    final brands = c.brands
        .where((b) => facets?.brandIds.contains(b.id) ?? false)
        .toList();
    final vendors = c.vendors
        .where((v) => facets?.vendorIds.contains(v.id) ?? false)
        .toList();
    final range = f.price ?? RangeValues(min, max);
    final on = AppColors.store.onHeader;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      maxChildSize: 0.94,
      builder: (_, scroll) => ColoredBox(
        color: context.theme.scaffoldBackgroundColor,
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(gradient: AppColors.headerGradient),
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Row(
                children: [
                  Icon(Icons.tune, color: on, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Filters',
                    style: TextStyle(
                      color: on,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  if (f.activeCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: on.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${f.activeCount}',
                        style: TextStyle(
                          color: on,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.close, color: on),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.all(_gap),
                children: [
                  if (facets == null && !failed)
                    const Padding(
                      padding: EdgeInsets.only(bottom: _gap),
                      child: PageLoader(),
                    ),
                  if (max > min)
                    _section('Price range', Icons.sell_outlined, [
                      Row(
                        children: [
                          Expanded(child: _priceBox('From', range.start)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('–', style: context.tt.titleMedium),
                          ),
                          Expanded(child: _priceBox('To', range.end)),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(top: _gap),
                          child: RangeSlider(
                            values: RangeValues(
                              range.start.clamp(min, max),
                              range.end.clamp(min, max),
                            ),
                            min: min,
                            max: max,
                            divisions: 100,
                            onChanged: (v) =>
                                setState(() => f = f.copyWith(price: v)),
                          ),
                        ),
                      ),
                    ]),
                  _section('Customer rating', Icons.star_outline_rounded, [
                    _row([
                      for (final r in [0.0, 4.5, 4.0, 3.0])
                        _Pick(
                          label: r == 0
                              ? 'Any'
                              : '${r.toStringAsFixed(r % 1 == 0 ? 0 : 1)}★+',
                          selected: f.minRating == r,
                          onTap: () =>
                              setState(() => f = f.copyWith(minRating: r)),
                        ),
                    ]),
                  ]),
                  _section(
                    'Availability & offers',
                    Icons.local_offer_outlined,
                    [
                      _row([
                        _Pick(
                          label: 'In stock',
                          icon: Icons.inventory_2_outlined,
                          tall: true,
                          selected: f.inStockOnly,
                          onTap: () => setState(
                            () => f = f.copyWith(inStockOnly: !f.inStockOnly),
                          ),
                        ),
                        _Pick(
                          label: 'On sale',
                          icon: Icons.percent_rounded,
                          tall: true,
                          selected: f.onSaleOnly,
                          onTap: () => setState(
                            () => f = f.copyWith(onSaleOnly: !f.onSaleOnly),
                          ),
                        ),
                        _Pick(
                          label: 'Free shipping',
                          icon: Icons.local_shipping_outlined,
                          tall: true,
                          selected: f.freeShippingOnly,
                          onTap: () => setState(
                            () => f = f.copyWith(
                              freeShippingOnly: !f.freeShippingOnly,
                            ),
                          ),
                        ),
                      ]),
                    ],
                  ),
                  if (brands.isNotEmpty)
                    _section('Brands', Icons.verified_outlined, [
                      _wrap([
                        for (final b in brands.take(
                          _allBrands ? brands.length : _few,
                        ))
                          _Pick(
                            label: b.name,
                            leading: b.image.isEmpty
                                ? null
                                : AppImage(
                                    b.image,
                                    width: 20,
                                    height: 20,
                                    fit: BoxFit.contain,
                                    background: Colors.white,
                                  ),
                            selected: f.brandIds.contains(b.id),
                            onTap: () => setState(() {
                              final set = {...f.brandIds};
                              set.remove(b.id) || set.add(b.id);
                              f = f.copyWith(brandIds: set);
                            }),
                          ),
                      ]),
                      if (brands.length > _few)
                        _more(
                          _allBrands,
                          brands.length,
                          () => setState(() => _allBrands = !_allBrands),
                        ),
                    ]),
                  if (widget.showVendors && vendors.length > 1)
                    _section('Stores', Icons.storefront_outlined, [
                      _wrap([
                        for (final v in vendors.take(
                          _allVendors ? vendors.length : _few,
                        ))
                          _Pick(
                            label: v.name,
                            leading: VendorLogo(v, size: 20),
                            selected: f.vendorIds.contains(v.id),
                            onTap: () => setState(() {
                              final set = {...f.vendorIds};
                              set.remove(v.id) || set.add(v.id);
                              f = f.copyWith(vendorIds: set);
                            }),
                          ),
                      ]),
                      if (vendors.length > _few)
                        _more(
                          _allVendors,
                          vendors.length,
                          () => setState(() => _allVendors = !_allVendors),
                        ),
                    ]),
                ],
              ),
            ),
            Container(
              color: context.cs.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(_gap),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              setState(() => f = const ProductFilter()),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: _gap),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, f),
                          child: const Text('Show results'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: _gap),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(_gap),
          decoration: BoxDecoration(
            color: context.cs.surface,
            borderRadius: BorderRadius.circular(4),
            boxShadow: softShadow(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: context.cs.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: _gap),
              ...children,
            ],
          ),
        ),
      );

  /// Choices of equal width in one line.
  Widget _row(List<Widget> items) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(child: item),
        ],
      ],
    ),
  );

  Widget _wrap(List<Widget> items) =>
      Wrap(spacing: _gap, runSpacing: _gap, children: items);

  Widget _priceBox(String label, double value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      border: Border.all(color: context.cs.outline),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.tt.bodySmall?.copyWith(fontSize: 11)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            context.money(value),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
      ],
    ),
  );

  Widget _more(bool open, int count, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(top: _gap),
    child: TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onTap,
      child: Text(open ? 'Show less' : 'Show all ($count)'),
    ),
  );
}

/// One choice of the filter sheet: in the header's colours once picked.
class _Pick extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;
  final bool tall; // icon above the label
  const _Pick({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.leading,
    this.tall = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.store.onHeader : context.cs.onSurface;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: selected ? AppColors.headerGradient : null,
            color: selected ? null : context.theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(4),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tall ? 4 : 12,
                vertical: 9,
              ),
              child: tall
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 20, color: color),
                        const SizedBox(height: 4),
                        text,
                      ],
                    )
                  : leading == null
                  ? text
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        leading!,
                        const SizedBox(width: 6),
                        Flexible(child: text),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
