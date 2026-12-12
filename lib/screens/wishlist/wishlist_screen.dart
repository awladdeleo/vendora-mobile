import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../main_shell.dart';

class WishlistScreen extends StatelessWidget {
  final bool inTab;
  const WishlistScreen({super.key, this.inTab = false});

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistProvider>();
    final products = context.read<CatalogProvider>().byIds(wish.ids);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !inTab,
        title: Text('Wishlist${products.isEmpty ? '' : ' (${products.length})'}'),
        actions: [
          if (products.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'cart') {
                  final cart = context.read<CartProvider>();
                  var n = 0;
                  for (final p in products.where((p) => p.inStock)) {
                    if (cart.add(p)) n++;
                  }
                  context.snack('$n item(s) moved to cart');
                } else if (v == 'clear') {
                  if (await confirmDialog(context, title: 'Clear wishlist?', message: 'Remove all saved items?', confirm: 'Clear', destructive: true)) {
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
      body: products.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'Your wishlist is empty',
              message: 'Tap the heart on any product to save it for later.',
              actionLabel: 'Discover products',
              onAction: () => inTab ? MainShell.of(context)?.goTo(ShellTab.home) : Navigator.of(context).popUntil((r) => r.isFirst),
            )
          : CustomScrollView(slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              SliverProductGrid(products),
            ]),
    );
  }
}
