import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/products.dart';
import '../../widgets/common.dart';
import 'store_detail_screen.dart';
import '../../widgets/app_header.dart';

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
    var list = c.vendors
        .where(
          (v) =>
              v.name.toLowerCase().contains(_q.toLowerCase()) ||
              v.tagline.toLowerCase().contains(_q.toLowerCase()),
        )
        .toList();
    if (widget.followedOnly) {
      list = list.where((v) => account.isFollowing(v.id)).toList();
    }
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
      appBar: AppHeader(
        title: Text(widget.followedOnly ? 'Followed Stores' : 'Stores'),
      ),
      body: PullRefresh(
        onRefresh: () => context.read<CatalogProvider>().load(),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                          hintText: 'Search stores',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Sort',
                    initialValue: _sort,
                    onSelected: (v) => setState(() => _sort = v),
                    itemBuilder: (_) => [
                      for (final s in [
                        'Top rated',
                        'Most reviewed',
                        'Most products',
                        'Newest',
                      ])
                        PopupMenuItem(value: s, child: Text(s)),
                    ],
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: context.cs.outline),
                        borderRadius: BorderRadius.circular(4),
                        color: context.cs.surface,
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.sort, size: 20),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? EmptyState(
                      icon: Icons.storefront_outlined,
                      title: widget.followedOnly
                          ? 'No followed stores'
                          : 'No stores found',
                      message: widget.followedOnly
                          ? 'Follow stores to get their latest deals in one place.'
                          : 'Try another name.',
                    )
                  : Paged(
                      key: ValueKey('$_q-$_sort'),
                      total: list.length,
                      size: 10,
                      builder: (context, shown) => ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: shown + (shown < list.length ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) =>
                            i < shown ? StoreCard(list[i]) : const PageLoader(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class StoreCard extends StatelessWidget {
  final Vendor v;
  const StoreCard(this.v, {super.key});
  @override
  Widget build(BuildContext context) {
    final following = context.watch<AccountProvider>().isFollowing(v.id);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(StoreDetailScreen(vendor: v)),
      child: Column(
        children: [
          Row(
            children: [
              VendorLogo(v, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            v.name,
                            style: context.tt.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (v.verified)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.verified,
                              size: 16,
                              color: AppColors.info,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      v.tagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        RatingInline(v.rating, size: 12),
                        Flexible(
                          child: Text(
                            '  ·  ${compactNumber(v.productCount)} products',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              following
                  ? OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () =>
                          context.read<AccountProvider>().toggleFollow(v.id),
                      child: const Text('Following'),
                    )
                  : FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () =>
                          context.read<AccountProvider>().toggleFollow(v.id),
                      child: const Text('Follow'),
                    ),
            ],
          ),
          const SizedBox(height: 12),
          ProductsBuilder(
            future: context.read<CatalogProvider>().shelf({
              'vendor': v.id,
              'sort': 'latest',
            }, perPage: 4),
            builder: (context, products) => Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: i < products.length
                          ? AspectRatio(
                              aspectRatio: ImageShapes.product,
                              child: AppImage(
                                products[i].thumbnail,
                                radius: 10,
                                fit: BoxFit.cover,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
            // holds the row's height until the pictures come
            loading: Row(
              children: const [
                _ThumbHole(),
                _ThumbHole(),
                _ThumbHole(),
                _ThumbHole(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// An empty picture slot, while the store card's thumbnails load.
class _ThumbHole extends StatelessWidget {
  const _ThumbHole();
  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 6),
      child: AspectRatio(aspectRatio: ImageShapes.product),
    ),
  );
}
