import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'common.dart';

/// A long list, a page at a time: [builder] is told how many to show, and
/// reaching the bottom brings the next page. Give it a new key when the list is
/// filtered or sorted, so it starts from the first page again.
class Paged extends StatefulWidget {
  final int total;
  final int size;
  final Widget Function(BuildContext context, int shown) builder;
  const Paged({super.key, required this.total, this.size = 10, required this.builder});
  @override
  State<Paged> createState() => _PagedState();
}

class _PagedState extends State<Paged> {
  late int _limit = widget.size;
  Timer? _more;

  @override
  void dispose() {
    _more?.cancel();
    super.dispose();
  }

  bool _near(ScrollMetrics m) {
    if (m.axis == Axis.vertical && m.extentAfter < 200 && _limit < widget.total && !(_more?.isActive ?? false)) {
      // long enough for the placeholder to be seen
      _more = Timer(const Duration(milliseconds: 300), () => setState(() => _limit += widget.size));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _near(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _near(n.metrics),
          child: widget.builder(context, math.min(_limit, widget.total)),
        ),
      );
}

/// The placeholder at the end of a list while the next page comes.
class PageLoader extends StatelessWidget {
  const PageLoader({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Shimmer(child: SkeletonBox(height: 56)),
      );
}
