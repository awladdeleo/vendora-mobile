import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';

/// The website's summary: the score out of 5, then how the stars split.
/// With [onPick] a row shows only the reviews with those stars.
class RatingSummary extends StatelessWidget {
  final ReviewPage totals;
  final int? picked;
  final ValueChanged<int?>? onPick;
  const RatingSummary(this.totals, {super.key, this.picked, this.onPick});

  @override
  Widget build(BuildContext context) {
    final total = totals.count == 0 ? 1 : totals.count;
    final good = (totals.stars[5] ?? 0) + (totals.stars[4] ?? 0);
    return Column(
      children: [
        Text.rich(
          TextSpan(
            text: totals.average.toStringAsFixed(1),
            style: const TextStyle(
              fontSize: 44,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
            children: [
              TextSpan(
                text: '/5',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: context.cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        RatingStars(totals.average, size: 20),
        const SizedBox(height: 6),
        Text(
          totals.count == 0
              ? 'No reviews yet'
              : 'Based on ${reviewCount(totals.count)}',
          style: context.tt.bodySmall,
        ),
        if (totals.count > 0) ...[
          const SizedBox(height: 12),
          StatusChip(
            '${(good * 100 / total).round()}% rated it 4 stars or more',
            AppColors.success,
            icon: Icons.thumb_up_alt,
          ),
        ],
        const Divider(height: 32),
        for (var s = 5; s >= 1; s--) _bar(context, s, total),
      ],
    );
  }

  Widget _bar(BuildContext context, int s, int total) {
    final n = totals.stars[s] ?? 0;
    final pick = onPick;
    return Material(
      color: picked == s
          ? context.cs.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: pick == null || n == 0
            ? null
            : () => pick(picked == s ? null : s),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 12,
                child: Text(
                  '$s',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.star, size: 13, color: AppColors.star),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: n / total,
                    minHeight: 8,
                    color: AppColors.star,
                    backgroundColor: context.cs.surfaceContainerHighest,
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '$n',
                  textAlign: TextAlign.end,
                  style: context.tt.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the website calls each number of stars (Review::COMMENT).
const ratingWords = ReviewDraft.words;

class ReviewTile extends StatelessWidget {
  final Review r;
  const ReviewTile(this.r, {super.key});

  String get _initials {
    final words = r.userName.trim().split(RegExp(r'\s+'));
    return words
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first.toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final stars = r.rating.round().clamp(1, 5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: context.cs.primary.withValues(alpha: 0.1),
            child: Text(
              _initials.isEmpty ? '?' : _initials,
              style: TextStyle(
                fontSize: 13,
                color: context.cs.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            r.userName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (r.verifiedPurchase)
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 13,
                                  color: AppColors.success,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Verified purchase',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(timeAgo(r.date), style: context.tt.bodySmall),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    RatingStars(r.rating, size: 15),
                    const SizedBox(width: 10),
                    Text(
                      ratingWords[stars - 1],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: stars >= 4
                            ? AppColors.success
                            : stars == 3
                            ? AppColors.warning
                            : AppColors.danger,
                      ),
                    ),
                  ],
                ),
                if (r.comment.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(r.comment, style: const TextStyle(height: 1.5)),
                ],
                if (r.images.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final url in r.images)
                        GestureDetector(
                          onTap: () => _photo(context, url),
                          child: AppImage(
                            url,
                            width: 72,
                            height: 72,
                            radius: 4,
                            fit: BoxFit.cover,
                          ),
                        ),
                    ],
                  ),
                ],
                if (r.vendorReply != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.only(left: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: context.cs.outline, width: 2),
                      ),
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.cs.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip('SELLER', context.cs.primary),
                          const SizedBox(height: 6),
                          Text(
                            r.vendorReply!,
                            style: const TextStyle(height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _photo(BuildContext context, String url) => showDialog<void>(
    context: context,
    builder: (context) => GestureDetector(
      onTap: () => Navigator.pop(context),
      child: InteractiveViewer(
        child: Center(child: Image.network(url, fit: BoxFit.contain)),
      ),
    ),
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

  /// The reviews read so far for the chosen stars, 10 at a time.
  final List<Review> _list = [];
  ReviewPage? _totals;
  int _page = 0;
  bool _last = false;
  bool _loading = false;
  String? _error;
  int _request = 0; // drops the answer to a filter no longer chosen

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || _last || _error != null) return;
    _loading = true;
    final request = _request;
    try {
      final res = await context.read<CatalogProvider>().reviews(
        widget.product.id,
        page: _page + 1,
        rating: _stars,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _page++;
        _last = _page >= res.lastPage;
        _totals = res;
        _list.addAll(res.items);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _filter(int? stars) {
    setState(() {
      _stars = stars;
      _list.clear();
      _page = 0;
      _last = false;
      _loading = false;
      _error = null;
      _request++;
    });
    _load();
  }

  bool _near(ScrollMetrics m) {
    if (m.axis == Axis.vertical && m.extentAfter < 300) _load();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final totals = _totals;
    return Scaffold(
      appBar: AppHeader(title: const Text('Reviews')),
      body: PullRefresh(
        onRefresh: () async => _filter(_stars),
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _near(n.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) => _near(n.metrics),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (totals != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: RatingSummary(
                        totals,
                        picked: _stars,
                        onPick: _filter,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in [null, 5, 4, 3, 2, 1])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              s == null
                                  ? 'All (${totals?.count ?? widget.product.reviewCount})'
                                  : '$s ★',
                            ),
                            selected: _stars == s,
                            onSelected: (_) => _filter(s),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final r in _list) ...[ReviewTile(r), const Divider()],
                if (_error != null)
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() => _error = null);
                        _load();
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text('$_error Tap to try again.'),
                    ),
                  )
                else if (!_last)
                  const PageLoader()
                else if (_list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.rate_review_outlined,
                      title: 'No reviews',
                      message: 'No reviews match this filter yet.',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
