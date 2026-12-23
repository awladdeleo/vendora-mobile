import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/utils.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../main_shell.dart';
import '../../widgets/app_header.dart';

class WishlistScreen extends StatelessWidget {
  final bool inTab;
  const WishlistScreen({super.key, this.inTab = false});

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistProvider>();
    final cat = context.watch<CatalogProvider>();
    final ids = wish.ids;
    // products still on the server are fetched as their page comes into view
    final gone = !cat.pending(ids) && cat.byIds(ids).isEmpty;
    return Scaffold(
      appBar: AppHeader(
        title: HeaderTitle(
          'Wishlist',
          count: ids.isEmpty || gone ? null : '${ids.length}',
        ),
        actions: [
          if (ids.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'cart') {
                  final cart = context.read<CartProvider>();
                  var n = 0;
                  await cat.ensure(ids);
                  if (!context.mounted) return;
                  for (final p in cat.byIds(ids).where((p) => p.inStock)) {
                    if (cart.add(p)) n++;
                  }
                  context.snack('$n item(s) moved to cart');
                } else if (v == 'clear') {
                  if (await confirmDialog(
                    context,
                    title: 'Clear wishlist?',
                    message: 'Remove all saved items?',
                    confirm: 'Clear',
                    destructive: true,
                  )) {
                    wish.clear();
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'cart', child: Text('Add all to cart')),
                PopupMenuItem(value: 'clear', child: Text('Clear wishlist')),
              ],
            ),
          const CartIconButton(),
        ],
      ),
      body: PullRefresh(
        onRefresh: () => context.read<CatalogProvider>().load(),
        child: ids.isEmpty || gone
            ? EmptyState(
                icon: Icons.favorite_border,
                title: 'Your wishlist is empty',
                message: 'Tap the heart on any product to save it for later.',
                actionLabel: 'Discover products',
                onAction: () => inTab
                    ? MainShell.of(context)?.goTo(ShellTab.home)
                    : Navigator.of(context).popUntil((r) => r.isFirst),
              )
            : Paged(
                total: ids.length,
                size: 10,
                builder: (context, shown) {
                  final page = ids.take(shown).toList();
                  final waiting = cat.pending(page);
                  if (waiting) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => cat.ensure(page),
                    );
                  }
                  return CustomScrollView(
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      SliverProductGrid(cat.byIds(page)),
                      if (waiting || shown < ids.length)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: PageLoader(),
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
