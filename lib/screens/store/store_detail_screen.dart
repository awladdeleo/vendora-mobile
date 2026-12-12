import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../chat/chat_screen.dart';
import '../coupons/coupons_screen.dart';
import '../shop/product_list_screen.dart';

class StoreDetailScreen extends StatelessWidget {
  final Vendor vendor;
  const StoreDetailScreen({super.key, required this.vendor});

  @override
  Widget build(BuildContext context) {
    final v = vendor;
    final cat = context.watch<CatalogProvider>();
    final products = cat.byVendor(v.id);
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    final coupons = cat.c.coupons.where((c) => c.vendorId == v.id && c.expiresAt.isAfter(DateTime.now())).toList();
    final categories = products.map((p) => p.subCategoryId).toSet().map(cat.c.category).whereType<Category>().toList();

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverAppBar(
              pinned: true,
              expandedHeight: 300,
              foregroundColor: Colors.white,
              backgroundColor: v.color,
              title: Text(v.name, style: const TextStyle(color: Colors.white)),
              actions: [
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => context.push(ProductListScreen(query: ProductQuery(title: v.name, vendorId: v.id))),
                ),
                const CartIconButton(color: Colors.white),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: Stack(fit: StackFit.expand, children: [
                  Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [v.color, Color.lerp(v.color, Colors.black, 0.45)!]))),
                  Opacity(opacity: 0.25, child: AppImage(v.banner, background: Colors.transparent)),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 108,
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                        child: VendorLogo(v, size: 60),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Flexible(child: Text(v.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))),
                            if (v.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, color: Colors.white, size: 18)),
                          ]),
                          Text(v.tagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
                          const SizedBox(height: 4),
                          Row(children: [
                            const Icon(Icons.star_rounded, color: AppColors.star, size: 16),
                            Flexible(
                              child: Text(' ${v.rating}  ·  ${compactNumber(v.followers + (following ? 1 : 0))} followers',
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 58,
                    child: Row(children: [
                      Expanded(
                        child: SizedBox(
                          height: 38,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              backgroundColor: following ? Colors.white24 : Colors.white,
                              foregroundColor: following ? Colors.white : v.color,
                            ),
                            onPressed: () {
                              final now = context.read<AccountProvider>().toggleFollow(v.id);
                              context.snack(now ? 'You are now following ${v.name}' : 'Unfollowed ${v.name}');
                            },
                            icon: Icon(following ? Icons.check : Icons.add, size: 18),
                            label: Text(following ? 'Following' : 'Follow'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 38,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            onPressed: () async {
                              if (await ensureLoggedIn(context, reason: 'Sign in to chat with ${v.name}.') && context.mounted) {
                                context.push(ChatScreen(vendor: v));
                              }
                            },
                            icon: const Icon(Icons.chat_bubble_outline, size: 18),
                            label: const Text('Chat'),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
              bottom: TabBar(
                isScrollable: true,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                dividerColor: Colors.transparent,
                tabs: const [Tab(text: 'Home'), Tab(text: 'All products'), Tab(text: 'Categories'), Tab(text: 'About')],
              ),
            ),
          ],
          body: TabBarView(children: [
            // Home
            CustomScrollView(slivers: [
              if (coupons.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(children: [for (final c in coupons) Padding(padding: const EdgeInsets.only(bottom: 10), child: CouponTicket(c))]),
                  ),
                ),
              const SliverToBoxAdapter(child: SectionHeader('Best sellers')),
              SliverToBoxAdapter(child: ProductCarousel((products.toList()..sort((a, b) => b.sold.compareTo(a.sold))).take(8).toList())),
              const SliverToBoxAdapter(child: SectionHeader('New in store')),
              SliverProductGrid((products.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt))).take(8).toList()),
            ]),
            // All products
            CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(children: [
                    Text('${products.length} products', style: context.tt.bodySmall),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => context.push(ProductListScreen(query: ProductQuery(title: v.name, vendorId: v.id))),
                      icon: const Icon(Icons.tune, size: 18),
                      label: const Text('Sort & filter'),
                    ),
                  ]),
                ),
              ),
              SliverProductGrid(products),
            ]),
            // Categories
            ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final c = categories[i];
                final n = products.where((p) => p.subCategoryId == c.id).length;
                return AppCard(
                  padding: const EdgeInsets.all(10),
                  onTap: () => context.push(ProductListScreen(query: ProductQuery(title: '${v.name} · ${c.name}', vendorId: v.id, categoryId: c.id))),
                  child: Row(children: [
                    AppImage(c.image, width: 52, height: 52, radius: 10, fit: BoxFit.contain),
                    const SizedBox(width: 12),
                    Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text('$n items', style: context.tt.bodySmall),
                    const Icon(Icons.chevron_right),
                  ]),
                );
              },
            ),
            // About
            ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('About ${v.name}', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(v.description, style: const TextStyle(height: 1.5)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(children: [
                  ListTile(leading: const Icon(Icons.location_on_outlined), title: const Text('Location'), trailing: Text(v.location)),
                  ListTile(leading: const Icon(Icons.calendar_today_outlined), title: const Text('Joined'), trailing: Text(fmtDate(v.joined))),
                  ListTile(leading: const Icon(Icons.inventory_2_outlined), title: const Text('Products'), trailing: Text('${v.productCount}')),
                  ListTile(leading: const Icon(Icons.reviews_outlined), title: const Text('Reviews'), trailing: Text('${v.reviewCount}')),
                  ListTile(leading: const Icon(Icons.quickreply_outlined), title: const Text('Response rate'), trailing: Text('${v.responseRate}%')),
                  ListTile(leading: const Icon(Icons.local_shipping_outlined), title: const Text('Ships in'), trailing: Text(v.shipsIn)),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
