import 'package:flutter/material.dart';

import '../core/utils.dart';
import 'common.dart';

/// The home page's shape while it loads: slider, categories, flash sale, product
/// rails and banners.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  static const _card = 168.0;

  @override
  Widget build(BuildContext context) {
    final w = context.width - 32;
    final railHeight = productCardExtent(context, _card);

    Widget title(double width) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Row(children: [SkeletonBox(width: width, height: 16), const Spacer(), const SkeletonBox(width: 44, height: 12)]),
        );

    Widget rail() => SizedBox(
          height: railHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => const SizedBox(
              width: _card,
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
        );

    Widget banner(double ratio) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: AspectRatio(aspectRatio: ratio, child: const SkeletonBox(height: null)),
        );

    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // slider, and its dots
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Center(child: SizedBox(width: (320 * 2.4).clamp(0, w), child: const AspectRatio(aspectRatio: 2.4, child: SkeletonBox(height: null)))),
      ),
      const SizedBox(height: 10),
      const Center(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SkeletonBox(width: 20, height: 6, radius: 3),
          SizedBox(width: 6),
          SkeletonBox(width: 6, height: 6, circle: true),
          SizedBox(width: 6),
          SkeletonBox(width: 6, height: 6, circle: true),
        ]),
      ),
      // categories
      title(130),
      SizedBox(
        height: 88,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 8,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, _) => const SizedBox(
            width: 72,
            child: Column(children: [
              SkeletonBox(width: 62, height: 62),
              SizedBox(height: 8),
              SkeletonBox(width: 50, height: 10),
            ]),
          ),
        ),
      ),
      // flash sale
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: SkeletonBox(width: w, height: 230),
      ),
      title(110),
      rail(),
      banner(3),
      title(140),
      rail(),
      banner(1.5),
      const SizedBox(height: 24),
    ]);

    return SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: Shimmer(child: body));
  }
}
