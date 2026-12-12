import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../search/search_screen.dart';

export '../../state/catalog_provider.dart' show ProductQuery, SortOption;

class ProductListScreen extends StatefulWidget {
  final ProductQuery query;
  final SortOption initialSort;
  final Widget? header;
  const ProductListScreen({super.key, required this.query, this.initialSort = SortOption.relevance, this.header});
  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late SortOption _sort = widget.initialSort;
  ProductFilter _filter = const ProductFilter();
  bool _grid = true;

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final base = cat.base(widget.query);
    final items = cat.apply(base, _filter, _sort);
    final topCat = widget.query.categoryId == null ? null : cat.c.category(widget.query.categoryId!);
    final subs = (topCat != null && topCat.parentId == null) ? topCat.children : const <Category>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.query.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => context.push(const SearchScreen())),
          const CartIconButton(),
        ],
      ),
      body: CustomScrollView(slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header),
        if (subs.isNotEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                children: [
                  _chip('All', _filter.subCategoryId == null, () => setState(() => _filter = _filter.copyWith(clearSub: true))),
                  for (final s in subs) _chip(s.name, _filter.subCategoryId == s.id, () => setState(() => _filter = _filter.copyWith(subCategoryId: s.id))),
                ],
              ),
            ),
          ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _ToolbarDelegate(
            child: Container(
              color: context.theme.scaffoldBackgroundColor,
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Row(children: [
                Expanded(child: Text('${items.length} results', style: context.tt.bodyMedium?.copyWith(color: context.cs.onSurfaceVariant))),
                TextButton.icon(
                  onPressed: _openSort,
                  icon: const Icon(Icons.swap_vert, size: 20),
                  label: Text(_sort == SortOption.relevance ? 'Sort' : _sort.label, overflow: TextOverflow.ellipsis),
                ),
                TextButton.icon(
                  onPressed: () => _openFilter(base),
                  icon: CountBadge(count: _filter.activeCount, child: const Icon(Icons.tune, size: 20)),
                  label: const Text('Filter'),
                ),
                IconButton(
                  tooltip: _grid ? 'List view' : 'Grid view',
                  icon: Icon(_grid ? Icons.view_agenda_outlined : Icons.grid_view_outlined),
                  onPressed: () => setState(() => _grid = !_grid),
                ),
              ]),
            ),
          ),
        ),
        if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No products found',
              message: _filter.activeCount > 0 ? 'Try removing some filters.' : 'Try another search or category.',
              actionLabel: _filter.activeCount > 0 ? 'Clear filters' : null,
              onAction: () => setState(() => _filter = const ProductFilter()),
            ),
          )
        else if (_grid)
          SliverProductGrid(items, padding: const EdgeInsets.fromLTRB(16, 4, 16, 24))
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => ProductListTile(items[i]),
            ),
          ),
      ]),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
          showCheckmark: false,
          selectedColor: context.cs.primary,
          labelStyle: TextStyle(color: selected ? Colors.white : context.cs.onSurface, fontWeight: FontWeight.w600),
        ),
      );

  void _openSort() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Sort by', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          RadioGroup<SortOption>(
            groupValue: _sort,
            onChanged: (v) {
              setState(() => _sort = v!);
              Navigator.pop(ctx);
            },
            child: Column(children: [
              for (final s in SortOption.values) RadioListTile<SortOption>(value: s, title: Text(s.label)),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _openFilter(List<Product> base) async {
    final r = await showModalBottomSheet<ProductFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FilterSheet(base: base, initial: _filter, showVendors: context.multiVendor && widget.query.vendorId == null),
    );
    if (r != null) setState(() => _filter = r);
  }
}

class _ToolbarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _ToolbarDelegate({required this.child});
  @override
  double get minExtent => 56;
  @override
  double get maxExtent => 56;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  bool shouldRebuild(covariant _ToolbarDelegate old) => true;
}

class FilterSheet extends StatefulWidget {
  final List<Product> base;
  final ProductFilter initial;
  final bool showVendors;
  const FilterSheet({super.key, required this.base, required this.initial, required this.showVendors});
  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late ProductFilter f = widget.initial;
  late final double _min;
  late final double _max;

  @override
  void initState() {
    super.initState();
    final prices = widget.base.map((p) => p.salePrice).toList();
    _min = prices.isEmpty ? 0 : prices.reduce((a, b) => a < b ? a : b).floorToDouble();
    _max = prices.isEmpty ? 100 : prices.reduce((a, b) => a > b ? a : b).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.read<CatalogProvider>().c;
    final brandIds = widget.base.map((p) => p.brandId).whereType<int>().toSet();
    final brands = c.brands.where((b) => brandIds.contains(b.id)).toList();
    final vendorIds = widget.base.map((p) => p.vendorId).toSet();
    final vendors = c.vendors.where((v) => vendorIds.contains(v.id)).toList();
    final range = f.price ?? RangeValues(_min, _max);

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 10),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            const Text('Filters', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const Spacer(),
            TextButton(onPressed: () => setState(() => f = const ProductFilter()), child: const Text('Reset')),
          ]),
        ),
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
            title('Price range'),
            if (_max > _min) ...[
              RangeSlider(
                values: RangeValues(range.start.clamp(_min, _max), range.end.clamp(_min, _max)),
                min: _min,
                max: _max,
                divisions: 50,
                labels: RangeLabels(context.money(range.start), context.money(range.end)),
                onChanged: (v) => setState(() => f = f.copyWith(price: v)),
              ),
              Row(children: [
                Text(context.money(range.start), style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(context.money(range.end), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ],
            title('Customer rating'),
            Wrap(spacing: 8, children: [
              for (final r in [0.0, 4.5, 4.0, 3.0])
                ChoiceChip(
                  label: Text(r == 0 ? 'Any' : '${r.toStringAsFixed(r % 1 == 0 ? 0 : 1)}★ & up'),
                  selected: f.minRating == r,
                  onSelected: (_) => setState(() => f = f.copyWith(minRating: r)),
                ),
            ]),
            title('Availability & offers'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('In stock only'),
              value: f.inStockOnly,
              onChanged: (v) => setState(() => f = f.copyWith(inStockOnly: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('On sale'),
              value: f.onSaleOnly,
              onChanged: (v) => setState(() => f = f.copyWith(onSaleOnly: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Free shipping'),
              value: f.freeShippingOnly,
              onChanged: (v) => setState(() => f = f.copyWith(freeShippingOnly: v)),
            ),
            if (brands.isNotEmpty) ...[
              title('Brands'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in brands)
                  FilterChip(
                    label: Text(b.name),
                    selected: f.brandIds.contains(b.id),
                    onSelected: (on) => setState(() {
                      final s = {...f.brandIds};
                      on ? s.add(b.id) : s.remove(b.id);
                      f = f.copyWith(brandIds: s);
                    }),
                  ),
              ]),
            ],
            if (widget.showVendors && vendors.length > 1) ...[
              title('Stores'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in vendors)
                  FilterChip(
                    avatar: VendorLogo(v, size: 20),
                    label: Text(v.name),
                    selected: f.vendorIds.contains(v.id),
                    onSelected: (on) => setState(() {
                      final s = {...f.vendorIds};
                      on ? s.add(v.id) : s.remove(v.id);
                      f = f.copyWith(vendorIds: s);
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 24),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, f),
                  child: Text('Show ${context.read<CatalogProvider>().apply(widget.base, f, SortOption.relevance).length} results'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
