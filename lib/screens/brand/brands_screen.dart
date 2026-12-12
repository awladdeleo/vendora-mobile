import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../shop/product_list_screen.dart';

class BrandsScreen extends StatefulWidget {
  const BrandsScreen({super.key});
  @override
  State<BrandsScreen> createState() => _BrandsScreenState();
}

class _BrandsScreenState extends State<BrandsScreen> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final brands = context.watch<CatalogProvider>().c.brands.where((b) => b.name.toLowerCase().contains(_q.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Brands')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(hintText: 'Search brands', prefixIcon: Icon(Icons.search), isDense: true),
          ),
        ),
        Expanded(
          child: brands.isEmpty
              ? const EmptyState(icon: Icons.sell_outlined, title: 'No brands found', message: 'Try a different name.')
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 156,
                  ),
                  itemCount: brands.length,
                  itemBuilder: (_, i) {
                    final b = brands[i];
                    return AppCard(
                      padding: const EdgeInsets.all(10),
                      onTap: () => context.push(ProductListScreen(query: ProductQuery(title: b.name, brandId: b.id))),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        LetterLogo(b.initials, b.color, size: 56, circle: true),
                        const SizedBox(height: 10),
                        Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${b.productCount} products', style: context.tt.bodySmall),
                      ]),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
