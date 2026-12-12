import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import 'store_detail_screen.dart';

class StoresScreen extends StatefulWidget {
  final bool followedOnly;
  const StoresScreen({super.key, this.followedOnly = false});
  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  String _q = '';
  String _sort = 'Top rated';

  @override
  Widget build(BuildContext context) {
    final c = context.watch<CatalogProvider>().c;
    final account = context.watch<AccountProvider>();
    var list = c.vendors.where((v) => v.name.toLowerCase().contains(_q.toLowerCase()) || v.tagline.toLowerCase().contains(_q.toLowerCase())).toList();
    if (widget.followedOnly) list = list.where((v) => account.isFollowing(v.id)).toList();
    switch (_sort) {
      case 'Top rated':
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case 'Most reviewed':
        list.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
      case 'Most products':
        list.sort((a, b) => b.productCount.compareTo(a.productCount));
      case 'Newest':
        list.sort((a, b) => b.joined.compareTo(a.joined));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.followedOnly ? 'Followed Stores' : 'Stores'),
        actions: const [CartIconButton()],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(hintText: 'Search stores', prefixIcon: Icon(Icons.search), isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Sort',
              initialValue: _sort,
              onSelected: (v) => setState(() => _sort = v),
              itemBuilder: (_) => [
                for (final s in ['Top rated', 'Most reviewed', 'Most products', 'Newest']) PopupMenuItem(value: s, child: Text(s)),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(border: Border.all(color: context.cs.outline), borderRadius: BorderRadius.circular(2), color: context.cs.surface),
                child: const Row(children: [Icon(Icons.sort, size: 20), SizedBox(width: 4), Icon(Icons.arrow_drop_down)]),
              ),
            ),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? EmptyState(
                  icon: Icons.storefront_outlined,
                  title: widget.followedOnly ? 'No followed stores' : 'No stores found',
                  message: widget.followedOnly ? 'Follow stores to get their latest deals in one place.' : 'Try another name.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => StoreCard(list[i]),
                ),
        ),
      ]),
    );
  }
}

class StoreCard extends StatelessWidget {
  final Vendor v;
  const StoreCard(this.v, {super.key});
  @override
  Widget build(BuildContext context) {
    final products = context.read<CatalogProvider>().byVendor(v.id).take(4).toList();
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(StoreDetailScreen(vendor: v)),
      child: Column(children: [
        Row(children: [
          VendorLogo(v, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(v.name, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                if (v.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: AppColors.info)),
              ]),
              Text(v.tagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
              const SizedBox(height: 4),
              Row(children: [
                RatingInline(v.rating, size: 12),
                Flexible(child: Text('  ·  ${compactNumber(v.productCount)} products', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall)),
              ]),
            ]),
          ),
          following
              ? OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: () => context.read<AccountProvider>().toggleFollow(v.id),
                  child: const Text('Following'),
                )
              : FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 16)),
                  onPressed: () => context.read<AccountProvider>().toggleFollow(v.id),
                  child: const Text('Follow'),
                ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final p in products)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: AspectRatio(aspectRatio: 1, child: AppImage(p.thumbnail, radius: 10, fit: BoxFit.contain, padding: const EdgeInsets.all(4))),
              ),
            ),
        ]),
      ]),
    );
  }
}
