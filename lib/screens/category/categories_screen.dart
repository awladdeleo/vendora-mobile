import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/products.dart';
import '../product/product_detail_screen.dart';
import '../shop/product_list_screen.dart';
import '../../widgets/app_header.dart';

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
    final newest = cat.shelf({
      'category': current.id,
      'sort': 'latest',
    }, perPage: 6);

    return Scaffold(
      appBar: AppHeader(
        key: ValueKey(current.id),
        title: const Text('Categories'),
      ),
      body: PullRefresh(
        onRefresh: () => context.read<CatalogProvider>().load(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 92,
              color: context.cs.surface,
              child: ListView.builder(
                padding: EdgeInsets.only(
                  top: 6,
                  bottom: 6 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: cats.length,
                itemBuilder: (_, i) {
                  final c = cats[i];
                  final sel = i == _selected;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => setState(() => _selected = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: sel ? AppColors.headerGradient : null,
                          color: sel
                              ? null
                              : context.theme.scaffoldBackgroundColor,
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: context.cs.surface,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: CategoryImage(c, size: 40),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              c.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.2,
                                fontWeight: sel
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: sel
                                    ? AppColors.store.onHeader
                                    : context.cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              // a new list for each category, so it starts at the top
              child: Paged(
                key: ValueKey(current.id),
                total: current.children.length,
                size: 15,
                builder: (context, shown) => ListView(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    12,
                    12,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    _CategoryHero(current),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(child: _Heading('Shop by type')),
                        TextButton(
                          onPressed: () => context.push(
                            ProductListScreen(
                              query: ProductQuery(
                                title: current.name,
                                categoryId: current.id,
                              ),
                            ),
                          ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LayoutBuilder(
                      builder: (context, box) {
                        final cols = box.maxWidth > 600 ? 5 : 3;
                        return GridView.count(
                          // without this the grid takes the bottom bar's height as padding
                          padding: EdgeInsets.zero,
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.8,
                          children: [
                            for (final s in current.children.take(shown))
                              Container(
                                decoration: BoxDecoration(
                                  color: context.cs.surface,
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: softShadow(context),
                                ),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(4),
                                    onTap: () => context.push(
                                      ProductListScreen(
                                        query: ProductQuery(
                                          title: s.name,
                                          categoryId: s.id,
                                        ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: AppImage(
                                              s.image,
                                              radius: 4,
                                              fit: BoxFit.contain,
                                              background: context.cs.surface,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            s.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (current.children.length > shown) const PageLoader(),
                    ProductsBuilder(
                      key: ValueKey(current.id),
                      future: newest,
                      loading: const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: PageLoader(),
                      ),
                      builder: (context, list) => list.isEmpty
                          ? const SizedBox.shrink()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 12),
                                _Heading('New in ${current.name}'),
                                const SizedBox(height: 8),
                                for (final p in list) ...[
                                  _MiniProductRow(p),
                                  const SizedBox(height: 8),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A section title with a short gradient mark before it.
class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 4,
        height: 16,
        decoration: BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );
}

class _CategoryHero extends StatelessWidget {
  final Category c;
  const _CategoryHero(this.c);
  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(4),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(
        ProductListScreen(
          query: ProductQuery(title: c.name, categoryId: c.id),
        ),
      ),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c.color, Color.lerp(c.color, Colors.black, 0.45)!],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Shop now →',
                        maxLines: 1,
                        style: TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 92,
                height: 92,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.cs.surface,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: AppImage(
                  c.image,
                  fit: BoxFit.contain,
                  background: Colors.transparent,
                ),
              ),
            ],
          ),
        ),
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
    child: Row(
      children: [
        AppImage(
          p.thumbnail,
          width: 58 * ImageShapes.product,
          height: 58,
          radius: 4,
          fit: BoxFit.cover,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 3),
              RatingInline(p.rating, size: 11),
              const SizedBox(height: 3),
              PriceRow(
                price: p.salePrice,
                original: p.hasDiscount ? p.price : null,
                fontSize: 13,
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right, size: 20, color: context.cs.onSurfaceVariant),
      ],
    ),
  );
}
