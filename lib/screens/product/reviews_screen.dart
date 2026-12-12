import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

class RatingSummary extends StatelessWidget {
  final Product p;
  const RatingSummary(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final counts = List.filled(5, 0);
    for (final r in p.reviews) {
      counts[(r.rating.round().clamp(1, 5)) - 1]++;
    }
    final total = p.reviews.isEmpty ? 1 : p.reviews.length;
    return Row(children: [
      Column(children: [
        Text(p.rating.toStringAsFixed(1), style: context.tt.headlineMedium?.copyWith(fontSize: 38)),
        RatingStars(p.rating, size: 16),
        const SizedBox(height: 4),
        Text('${p.reviews.length} reviews', style: context.tt.bodySmall),
      ]),
      const SizedBox(width: 24),
      Expanded(
        child: Column(children: [
          for (var s = 5; s >= 1; s--)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(width: 12, child: Text('$s', style: context.tt.bodySmall)),
                const Icon(Icons.star_rounded, size: 13, color: AppColors.star),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: counts[s - 1] / total,
                      minHeight: 7,
                      color: AppColors.star,
                      backgroundColor: context.cs.surfaceContainerHighest,
                    ),
                  ),
                ),
                SizedBox(width: 28, child: Text('${counts[s - 1]}', textAlign: TextAlign.end, style: context.tt.bodySmall)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

class ReviewTile extends StatelessWidget {
  final Review r;
  const ReviewTile(this.r, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: context.cs.primary.withValues(alpha: 0.12),
              child: Text(r.userName[0], style: TextStyle(color: context.cs.primary, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.userName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Row(children: [
                  RatingStars(r.rating, size: 13),
                  const SizedBox(width: 6),
                  Flexible(child: Text(fmtDate(r.date), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall)),
                ]),
              ]),
            ),
            if (r.verifiedPurchase) const StatusChip('Verified', AppColors.success, icon: Icons.verified_outlined),
          ]),
          const SizedBox(height: 8),
          Text(r.comment, style: const TextStyle(height: 1.45)),
          if (r.vendorReply != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              width: double.infinity,
              decoration: BoxDecoration(color: context.cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(2)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Seller response', style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(r.vendorReply!, style: context.tt.bodyMedium),
              ]),
            ),
          const SizedBox(height: 4),
          Row(children: [
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30), visualDensity: VisualDensity.compact),
              onPressed: () => context.snack('Thanks for your feedback'),
              icon: const Icon(Icons.thumb_up_outlined, size: 16),
              label: const Text('Helpful'),
            ),
          ]),
        ]),
      );
}

class ReviewsScreen extends StatefulWidget {
  final Product product;
  const ReviewsScreen({super.key, required this.product});
  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  int? _stars;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final list = _stars == null ? p.reviews : p.reviews.where((r) => r.rating.round() == _stars).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: RatingSummary(p))),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final s in [null, 5, 4, 3, 2, 1])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(s == null ? 'All (${p.reviews.length})' : '$s ★'),
                  selected: _stars == s,
                  onSelected: (_) => setState(() => _stars = s),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(icon: Icons.rate_review_outlined, title: 'No reviews', message: 'No reviews match this filter yet.'),
          )
        else
          for (final r in list) ...[ReviewTile(r), const Divider()],
      ]),
    );
  }
}
