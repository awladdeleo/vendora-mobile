import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';
import '../search/search_screen.dart';
import '../shop/product_list_screen.dart';

/// Two-pane category browser: top-level rail on the left, sub-categories on the right.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final cats = cat.c.categories;
    final current = cats[_selected];
    final top = cat.trending.where((p) => p.categoryId == current.id).take(6).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => context.push(const SearchScreen())),
          const CartIconButton(),
        ],
      ),
      body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 96,
          color: context.cs.surface,
          child: ListView.builder(
            itemCount: cats.length,
            itemBuilder: (_, i) {
              final c = cats[i];
              final sel = i == _selected;
              return InkWell(
                onTap: () => setState(() => _selected = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                  decoration: BoxDecoration(
                    color: sel ? context.theme.scaffoldBackgroundColor : Colors.transparent,
                    border: Border(left: BorderSide(color: sel ? context.cs.primary : Colors.transparent, width: 3)),
                  ),
                  child: Column(children: [
                    Icon(c.icon, color: sel ? c.color : context.cs.onSurfaceVariant),
                    const SizedBox(height: 6),
                    Text(
                      c.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                        color: sel ? context.cs.onSurface : context.cs.onSurfaceVariant,
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(14), children: [
            _CategoryHero(current),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Text('Shop by type', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              TextButton(
                onPressed: () => context.push(ProductListScreen(query: ProductQuery(title: current.name, categoryId: current.id))),
                child: const Text('View all'),
              ),
            ]),
            const SizedBox(height: 6),
            LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth > 600 ? 5 : 3;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
                children: [
                  for (final s in current.children)
                    InkWell(
                      borderRadius: BorderRadius.circular(2),
                      onTap: () => context.push(ProductListScreen(query: ProductQuery(title: s.name, categoryId: s.id))),
                      child: Column(children: [
                        Expanded(child: AppImage(s.image, radius: 14, fit: BoxFit.contain, padding: const EdgeInsets.all(8), background: context.cs.surface)),
                        const SizedBox(height: 6),
                        Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        Text('${s.productCount} items', style: context.tt.bodySmall?.copyWith(fontSize: 10.5)),
                      ]),
                    ),
                ],
              );
            }),
            if (top.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Best sellers', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              for (final p in top) ...[
                _MiniProductRow(p),
                const SizedBox(height: 8),
              ],
            ],
          ]),
        ),
      ]),
    );
  }
}

class _CategoryHero extends StatelessWidget {
  final Category c;
  const _CategoryHero(this.c);
  @override
  Widget build(BuildContext context) => Material(
        borderRadius: BorderRadius.circular(2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(ProductListScreen(query: ProductQuery(title: c.name, categoryId: c.id))),
          child: Ink(
            decoration: BoxDecoration(gradient: LinearGradient(colors: [c.color, Color.lerp(c.color, Colors.black, 0.3)!])),
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text('${c.productCount} products', style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 8),
                    const Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(child: Text('Shop now', overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                      Icon(Icons.arrow_forward, color: Colors.white, size: 16),
                    ]),
                  ]),
                ),
              ),
              SizedBox(width: 100, height: 120, child: AppImage(c.image, fit: BoxFit.contain, background: Colors.transparent, padding: const EdgeInsets.all(8))),
            ]),
          ),
        ),
      );
}

class _MiniProductRow extends StatelessWidget {
  final Product p;
  const _MiniProductRow(this.p);
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(8),
        onTap: () => context.push(ProductDetailScreen(product: p)),
        child: Row(children: [
          AppImage(p.thumbnail, width: 56, height: 56, radius: 10, fit: BoxFit.contain),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 4),
              PriceRow(price: p.salePrice, original: p.hasDiscount ? p.price : null, fontSize: 13),
            ]),
          ),
          RatingInline(p.rating, size: 11),
        ]),
      );
}
