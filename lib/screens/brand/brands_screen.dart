import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/utils.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../shop/product_list_screen.dart';
import '../../widgets/app_header.dart';

class BrandsScreen extends StatefulWidget {
  const BrandsScreen({super.key});
  @override
  State<BrandsScreen> createState() => _BrandsScreenState();
}

class _BrandsScreenState extends State<BrandsScreen> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final brands = context
        .watch<CatalogProvider>()
        .c
        .brands
        .where((b) => b.name.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppHeader(title: const Text('Brands')),
      body: PullRefresh(
        onRefresh: () => context.read<CatalogProvider>().load(),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SizedBox(
                height: 40,
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: const InputDecoration(
                    hintText: 'Search brands',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            Expanded(
              child: brands.isEmpty
                  ? const EmptyState(
                      icon: Icons.sell_outlined,
                      title: 'No brands found',
                      message: 'Try a different name.',
                    )
                  : Paged(
                      key: ValueKey(_q),
                      total: brands.length,
                      size: 18,
                      builder: (context, shown) => GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 160,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              mainAxisExtent: 156,
                            ),
                        itemCount: shown + (shown < brands.length ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= shown) return const PageLoader();
                          final b = brands[i];
                          return AppCard(
                            padding: const EdgeInsets.all(10),
                            onTap: () => context.push(
                              ProductListScreen(
                                query: ProductQuery(
                                  title: b.name,
                                  brandId: b.id,
                                ),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                BrandImage(b, size: 56),
                                const SizedBox(height: 10),
                                Text(
                                  b.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${b.productCount} products',
                                  style: context.tt.bodySmall,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
