import 'package:flutter/material.dart';

import '../data/models.dart';
import '../state/product_feed.dart';
import 'common.dart';

/// Loads the feed's next page as the list inside nears its end.
class FeedScroll extends StatelessWidget {
  final ProductFeed feed;
  final Widget Function(BuildContext context) builder;
  const FeedScroll({super.key, required this.feed, required this.builder});

  bool _near(ScrollMetrics m) {
    // not during layout: the feed tells its listeners to rebuild
    if (m.axis == Axis.vertical && m.extentAfter < 400) feed.loadMore();
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _near(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _near(n.metrics),
          child: ListenableBuilder(listenable: feed, builder: (context, _) => builder(context)),
        ),
      );
}

/// The end of a feed that could not load: what went wrong, and a way to retry.
class FeedError extends StatelessWidget {
  final ProductFeed feed;
  const FeedError(this.feed, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(feed.error ?? '', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: feed.retry, icon: const Icon(Icons.refresh, size: 18), label: const Text('Try again')),
        ]),
      );
}

/// Builds with products once they have arrived ([loading] until then).
class ProductsBuilder extends StatelessWidget {
  final Future<List<Product>> future;
  final Widget Function(BuildContext context, List<Product> products) builder;
  final Widget loading;
  const ProductsBuilder({super.key, required this.future, required this.builder, this.loading = const ProductRailSkeleton()});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Product>>(
        future: future,
        builder: (context, snap) => snap.hasData ? builder(context, snap.data!) : (snap.hasError ? const SizedBox.shrink() : loading),
      );
}

/// A row of product cards still on their way: what a product rail shows until it has loaded.
class ProductRailSkeleton extends StatelessWidget {
  const ProductRailSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: productCardExtent(context, 168),
        child: Shimmer(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => const SizedBox(
              width: 168,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: SkeletonBox(height: null)),
                SizedBox(height: 10),
                SkeletonBox(height: 12),
                SizedBox(height: 6),
                FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: 12)),
                SizedBox(height: 10),
                FractionallySizedBox(widthFactor: 0.4, child: SkeletonBox(height: 14)),
                SizedBox(height: 10),
              ]),
            ),
          ),
        ),
      );
}
