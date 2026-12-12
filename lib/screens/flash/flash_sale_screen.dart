import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/add_to_cart_sheet.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';

/// All flash sales: live now and upcoming.
class FlashSalesScreen extends StatelessWidget {
  const FlashSalesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final sales = context.watch<CatalogProvider>().c.flashSales.where((s) => s.endsAt.isAfter(DateTime.now())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Flash Sales')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sales.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (_, i) {
          final s = sales[i];
          final products = context.read<CatalogProvider>().flashProducts(s);
          return Material(
            borderRadius: BorderRadius.circular(2),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push(FlashSaleScreen(sale: s)),
              child: Ink(
                decoration: BoxDecoration(gradient: s.gradient),
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(s.title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))),
                    StatusChip(s.active ? 'LIVE' : 'UPCOMING', Colors.white, icon: s.active ? Icons.circle : Icons.schedule),
                  ]),
                  const SizedBox(height: 4),
                  Text(s.subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                  const SizedBox(height: 12),
                  Row(children: [
                    Text(s.active ? 'Ends in  ' : 'Starts in  ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Countdown(endsAt: s.active ? s.endsAt : s.startsAt, light: true),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final p in products.take(4))
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: AspectRatio(aspectRatio: 1, child: AppImage(p.thumbnail, radius: 12, fit: BoxFit.contain, padding: const EdgeInsets.all(6))),
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class FlashSaleScreen extends StatelessWidget {
  final FlashSale sale;
  const FlashSaleScreen({super.key, required this.sale});
  @override
  Widget build(BuildContext context) {
    final products = context.watch<CatalogProvider>().flashProducts(sale);
    final upcoming = sale.upcoming;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 170,
          foregroundColor: Colors.white,
          backgroundColor: AppColors.accent,
          actions: const [CartIconButton(color: Colors.white)],
          flexibleSpace: FlexibleSpaceBar(
            title: Text(sale.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            background: Container(
              decoration: BoxDecoration(gradient: sale.gradient),
              padding: const EdgeInsets.fromLTRB(16, 90, 16, 50),
              child: Row(children: [
                Text(upcoming ? 'Starts in  ' : 'Ends in  ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Countdown(endsAt: upcoming ? sale.startsAt : sale.endsAt, light: true, size: 15),
                  ),
                ),
              ]),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList.separated(
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _FlashRow(products[i], upcoming: upcoming),
          ),
        ),
      ]),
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
      child: Row(children: [
        Stack(children: [
          AppImage(p.thumbnail, width: 100, height: 100, radius: 12, fit: BoxFit.contain, padding: const EdgeInsets.all(6)),
          if (p.hasDiscount) Positioned(left: 4, top: 4, child: DiscountBadge(p.activeDiscount, flash: true)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            PriceRow(price: p.salePrice, original: p.price, fontSize: 17),
            const SizedBox(height: 8),
            // the store doesn't cap flash-sale stock: no "claimed" bar
            if (f != null && f.totalStock > 0)
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      color: AppColors.accent,
                      backgroundColor: AppColors.accent.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${f.totalStock - f.sold} left', style: context.tt.bodySmall?.copyWith(color: AppColors.accent, fontWeight: FontWeight.w700)),
              ]),
          ]),
        ),
        const SizedBox(width: 8),
        upcoming
            ? OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 10)),
                onPressed: () => context.snack('Reminder set. We will notify you when the sale starts.'),
                child: const Text('Remind'),
              )
            : FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  backgroundColor: AppColors.accent,
                ),
                onPressed: p.inStock ? () => showAddToCartSheet(context, p) : null,
                child: const Text('Grab'),
              ),
      ]),
    );
  }
}
