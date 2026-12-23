import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../screens/auth/login_screen.dart';
import '../screens/cart/cart_screen.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';

/// Network image with a soft placeholder and an error fallback.
class AppImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double radius;
  final double? width;
  final double? height;
  final Color? background;
  final EdgeInsets padding;
  /// Decode the picture at its full size (for zooming), not at the size shown.
  final bool fullRes;
  const AppImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.width,
    this.height,
    this.background,
    this.padding = EdgeInsets.zero,
    this.fullRes = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = background ?? (context.isDark ? const Color(0xFF20232E) : const Color(0xFFF2F3F7));
    final img = url.isEmpty
        ? _fallback(context)
        : fullRes
        ? _network(null)
        : LayoutBuilder(
            // decoding at the size shown keeps memory low, so lists scroll smoothly
            builder: (ctx, box) {
              final side = [width ?? box.maxWidth, height ?? box.maxHeight].where((v) => v.isFinite).fold(0.0, math.max);
              return _network(side > 0 ? (side * MediaQuery.devicePixelRatioOf(ctx)).ceil() : null);
            },
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius > 0 ? 2 : 0),
      child: Container(width: width, height: height, color: bg, padding: padding, child: img),
    );
  }

  // the placeholder is a shimmer on one shared clock (see ShimmerClock), so many at once stay smooth
  Widget _network(int? cacheWidth) => Image.network(
    url,
    fit: fit,
    width: width,
    height: height,
    cacheWidth: cacheWidth,
    gaplessPlayback: true,
    loadingBuilder: (ctx, child, progress) => progress == null ? child : const ImageSkeleton(),
    errorBuilder: (ctx, e, s) => _fallback(ctx),
  );

  Widget _fallback(BuildContext context) =>
      Center(child: Icon(Icons.image_outlined, color: context.cs.onSurfaceVariant.withValues(alpha: 0.5), size: 28));
}

/// The soft card shadow (cards have no border).
List<BoxShadow> softShadow(BuildContext context) => [
  BoxShadow(
    color: Colors.black.withValues(alpha: context.isDark ? 0.4 : 0.07),
    blurRadius: 12,
    offset: const Offset(0, 3),
  ),
];

/// One clock for every shimmer on screen, so a page full of placeholders costs one
/// ticker, and none at all when nothing is loading.
class ShimmerClock extends ValueNotifier<double> {
  ShimmerClock._() : super(0);
  static final instance = ShimmerClock._();
  static const _period = 1300;
  Ticker? _ticker;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    final ticker = _ticker ??= Ticker((d) => value = (d.inMilliseconds % _period) / _period);
    if (!ticker.isActive) ticker.start();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _ticker?.stop();
  }

  /// Where the light band is: -1 .. 2, so it crosses the whole box.
  double get band => value * 3 - 1;
}

/// The gradient of a shimmer with the band at [t].
LinearGradient _shimmerGradient(Color base, Color shine, double t) => LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [base, shine, base],
      stops: [(t - 0.35).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.35).clamp(0.0, 1.0)],
    );

/// A light band sweeping across its child: the "loading" look of every skeleton.
class Shimmer extends StatelessWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final base = dark ? const Color(0xFF242836) : const Color(0xFFE9EBF1);
    final shine = dark ? const Color(0xFF323748) : const Color(0xFFF7F8FB);
    final clock = ShimmerClock.instance;
    return AnimatedBuilder(
      animation: clock,
      child: child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => _shimmerGradient(base, shine, clock.band).createShader(rect),
        child: child,
      ),
    );
  }
}

/// A picture on its way: a shimmering block, drawn without an extra layer so a grid of them stays smooth.
class ImageSkeleton extends StatelessWidget {
  const ImageSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final base = dark ? const Color(0xFF242836) : const Color(0xFFE9EBF1);
    final shine = dark ? const Color(0xFF323748) : const Color(0xFFF7F8FB);
    final clock = ShimmerClock.instance;
    return AnimatedBuilder(
      animation: clock,
      builder: (_, _) => DecoratedBox(decoration: BoxDecoration(gradient: _shimmerGradient(base, shine, clock.band)), child: const SizedBox.expand()),
    );
  }
}

class _Pulse extends StatelessWidget {
  const _Pulse();
  @override
  Widget build(BuildContext context) =>
      Shimmer(child: Container(color: context.isDark ? const Color(0xFF242836) : const Color(0xFFE9EBF1)));
}

/// The small turning ring on a button that is working, in the button's own text colour.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 16,
    child: CircularProgressIndicator(strokeWidth: 2.2, color: IconTheme.of(context).color),
  );
}

/// Grey placeholder block for loading skeletons (put several inside one [Shimmer]
/// via [SkeletonBox] for a single sweep, or use this one on its own).
class Skeleton extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 4});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(width: width, height: height, child: const _Pulse()),
  );
}

/// A plain grey block, for layouts wrapped in one [Shimmer].
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;
  final bool circle;
  const SkeletonBox({super.key, this.width, this.height = 12, this.radius = 4, this.circle = false});
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.isDark ? const Color(0xFF242836) : const Color(0xFFE9EBF1),
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
    ),
  );
}

/// Loading placeholder for lists: rows of a leading block and two lines of text.
class SkeletonList extends StatelessWidget {
  final int count;
  final bool avatar; // a round leading block instead of a square one
  final double leading;
  final bool card; // each row on its own card
  final EdgeInsets padding;
  const SkeletonList({
    super.key,
    this.count = 6,
    this.avatar = false,
    this.leading = 48,
    this.card = true,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Shimmer(
    child: ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, _) => SizedBox(height: card ? 12 : 18),
      itemBuilder: (_, i) {
        final row = Row(
          children: [
            if (leading > 0) ...[SkeletonBox(width: leading, height: leading, circle: avatar), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(widthFactor: i.isEven ? 0.7 : 0.55, child: const SkeletonBox(height: 13)),
                  const SizedBox(height: 8),
                  FractionallySizedBox(widthFactor: i.isEven ? 0.45 : 0.6, child: const SkeletonBox(height: 11)),
                ],
              ),
            ),
          ],
        );
        return card
            ? Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cs.surface,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: softShadow(context),
                ),
                child: row,
              )
            : row;
      },
    ),
  );
}

/// Loading placeholder for a product grid: image, two lines and a price per card.
class SkeletonGrid extends StatelessWidget {
  final int count;
  final bool sliver;
  final EdgeInsets padding; // of the sliver
  const SkeletonGrid({super.key, this.count = 6, this.sliver = false, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16)});

  static Widget _card(BuildContext context) => Container(
    decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(4), boxShadow: softShadow(context)),
    clipBehavior: Clip.antiAlias,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(aspectRatio: 1, child: SkeletonBox(radius: 0)),
        Padding(
          padding: EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 12),
              SizedBox(height: 6),
              FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: 12)),
              SizedBox(height: 10),
              FractionallySizedBox(widthFactor: 0.4, child: SkeletonBox(height: 14)),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cols = context.width >= 900 ? 4 : (context.width >= 600 ? 3 : 2);
    const delegate = 0.62;
    if (sliver) {
      return SliverPadding(
        padding: padding,
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: delegate,
          ),
          delegate: SliverChildBuilderDelegate((c, _) => Shimmer(child: _card(c)), childCount: count),
        ),
      );
    }
    return Shimmer(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: delegate,
        ),
        itemCount: count,
        itemBuilder: (c, _) => _card(c),
      ),
    );
  }
}

/// Loading placeholder for a detail page: a header block and paragraphs.
class SkeletonDetail extends StatelessWidget {
  final double headerHeight;
  const SkeletonDetail({super.key, this.headerHeight = 120});
  @override
  Widget build(BuildContext context) => Shimmer(
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        SkeletonBox(height: headerHeight),
        const SizedBox(height: 18),
        const FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.6, child: SkeletonBox(height: 16)),
        const SizedBox(height: 14),
        for (var i = 0; i < 3; i++) ...[const SkeletonBox(height: 64), const SizedBox(height: 12)],
        const FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.8, child: SkeletonBox(height: 12)),
        const SizedBox(height: 8),
        const FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.5, child: SkeletonBox(height: 12)),
      ],
    ),
  );
}

/// Loading placeholder for text (an article body, a message thread).
class SkeletonParagraph extends StatelessWidget {
  final int lines;
  const SkeletonParagraph({super.key, this.lines = 6});
  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines; i++) ...[
          FractionallySizedBox(widthFactor: i == lines - 1 ? 0.55 : (i.isEven ? 1 : 0.92), child: const SkeletonBox(height: 12)),
          const SizedBox(height: 10),
        ],
      ],
    ),
  );
}

/// Loading placeholder for a message thread: bubbles on both sides.
class SkeletonChat extends StatelessWidget {
  final int count;
  const SkeletonChat({super.key, this.count = 6});
  @override
  Widget build(BuildContext context) => Shimmer(
    child: ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final mine = i.isEven;
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: [0.62, 0.48, 0.7, 0.4][i % 4],
            child: SkeletonBox(height: i % 3 == 0 ? 58 : 40, radius: 4),
          ),
        );
      },
    ),
  );
}

/// A category's own image (Admin > Categories), whole, in its upload shape;
/// its icon when it has none.
class CategoryImage extends StatelessWidget {
  final Category category;
  final double size;
  final bool selected;
  const CategoryImage(this.category, {super.key, this.size = 62, this.selected = true});
  @override
  Widget build(BuildContext context) {
    final c = category;
    if (c.image.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
        child: Icon(c.icon, color: selected ? c.color : context.cs.onSurfaceVariant, size: size * 0.45),
      );
    }
    return Opacity(
      opacity: selected ? 1 : 0.75,
      child: AppImage(c.image, width: size * ImageShapes.category, height: size, radius: 4, fit: BoxFit.contain, background: context.cs.surface),
    );
  }
}

/// A brand's logo (Admin > Brands), whole, on a white disc; its initials when it has none.
class BrandImage extends StatelessWidget {
  final Brand brand;
  final double size;
  const BrandImage(this.brand, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final b = brand;
    if (b.image.isEmpty) return LetterLogo(b.initials, b.color, size: size);
    // a square tile, like the website's brand slider and /brands page (not a circle)
    return Container(
      width: size * ImageShapes.brand,
      height: size,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4), boxShadow: softShadow(context)),
      padding: EdgeInsets.all(size * 0.1),
      child: AppImage(b.image, fit: BoxFit.contain, background: Colors.white),
    );
  }
}

/// The website's stars: five solid ones, coloured as far as the rating goes.
class RatingStars extends StatelessWidget {
  final double rating;
  final double size;
  const RatingStars(this.rating, {super.key, this.size = 14});

  Widget _five(Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 0; i < 5; i++) Icon(Icons.star, size: size, color: color)],
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${rating.toStringAsFixed(1)} out of 5 stars',
    child: Stack(
      children: [
        _five(context.cs.onSurface.withValues(alpha: 0.16)),
        ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: (rating / 5).clamp(0.0, 1.0),
            child: _five(AppColors.star),
          ),
        ),
      ],
    ),
  );
}

/// The stars with the number of reviews beside them, for cards and lists.
class RatingInline extends StatelessWidget {
  final double rating;
  final int? count;
  final double size;
  const RatingInline(this.rating, {super.key, this.count, this.size = 13});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RatingStars(rating, size: size + 1),
      if (count != null)
        Flexible(
          child: Text(
            ' (${reviewCount(count!)})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size, color: context.cs.onSurfaceVariant),
          ),
        ),
    ],
  );
}

String reviewCount(int n) => n == 1 ? '1 review' : '$n reviews';

class DiscountBadge extends StatelessWidget {
  final double percent;
  final bool flash;
  const DiscountBadge(this.percent, {super.key, this.flash = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      gradient: flash ? AppColors.saleGradient : null,
      color: flash ? null : AppColors.danger,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (flash) const Icon(Icons.bolt, size: 12, color: Colors.white),
        Text(
          // a discount under 1% still reads as one, not as "-0%"
          '-${percent < 1 ? 1 : percent.round()}%',
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class PriceRow extends StatelessWidget {
  final double price;
  final double? original;
  final double fontSize;
  const PriceRow({super.key, required this.price, this.original, this.fontSize = 15});
  @override
  Widget build(BuildContext context) {
    final showOriginal = original != null && original! > price + 0.004;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(
          context.money(price),
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w800, color: showOriginal ? AppColors.sale : context.cs.onSurface),
        ),
        if (showOriginal)
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Text(
              context.money(original!),
              style: TextStyle(fontSize: fontSize * 0.75, color: context.cs.onSurfaceVariant, decoration: TextDecoration.lineThrough),
            ),
          ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  final Widget? trailing;
  final EdgeInsets padding;
  const SectionHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.onSeeAll,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 8, 10),
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
              if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: context.tt.bodySmall)],
            ],
          ),
        ),
        ?trailing,
        if (onSeeAll != null)
          TextButton(
            // only as tall as its text, so it doesn't push the sections apart
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
            ),
            onPressed: onSeeAll,
            child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('See all'), Icon(Icons.chevron_right, size: 18)]),
          ),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(color: context.cs.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
            child: Icon(icon, size: 50, color: context.cs.primary),
          ),
          const SizedBox(height: 20),
          Text(title, style: context.tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            message,
            style: context.tt.bodyMedium?.copyWith(color: context.cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onAction,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(actionLabel!)),
            ),
          ],
        ],
      ),
    ),
  );
}

class QtyStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final bool compact;
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 99, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final s = compact ? 30.0 : 40.0;
    Widget btn(IconData i, bool enabled, VoidCallback f) => InkWell(
      onTap: enabled ? f : null,
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: s,
        height: s,
        child: Icon(i, size: compact ? 16 : 20, color: enabled ? context.cs.onSurface : context.cs.onSurfaceVariant.withValues(alpha: 0.4)),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: context.cs.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, value > min, () => onChanged(value - 1)),
          SizedBox(
            width: compact ? 28 : 36,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15),
            ),
          ),
          btn(Icons.add, value < max, () => onChanged(value + 1)),
        ],
      ),
    );
  }
}

/// Ticking hh:mm:ss countdown.
class Countdown extends StatefulWidget {
  final DateTime endsAt;
  final bool light;
  final double size;
  final VoidCallback? onFinished;
  const Countdown({super.key, required this.endsAt, this.light = false, this.size = 13, this.onFinished});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.endsAt.isBefore(DateTime.now())) {
        _t?.cancel();
        widget.onFinished?.call();
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var d = widget.endsAt.difference(DateTime.now());
    if (d.isNegative) d = Duration.zero;
    final days = d.inDays;
    final parts = [d.inHours % 24, d.inMinutes % 60, d.inSeconds % 60].map((v) => v.toString().padLeft(2, '0')).toList();
    Widget box(String s) => Container(
      padding: EdgeInsets.symmetric(horizontal: widget.size * 0.4, vertical: widget.size * 0.2),
      decoration: BoxDecoration(color: widget.light ? Colors.white : const Color(0xFF1D2939), borderRadius: BorderRadius.circular(4)),
      child: Text(
        s,
        style: TextStyle(
          color: widget.light ? AppColors.sale : Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: widget.size,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final sep = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Text(
        ':',
        style: TextStyle(fontWeight: FontWeight.w800, color: widget.light ? Colors.white : context.cs.onSurface),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (days > 0) ...[box('${days}d'), sep],
        box(parts[0]),
        sep,
        box(parts[1]),
        sep,
        box(parts[2]),
      ],
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusChip(this.label, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

/// Filled button that shows a pulsing bar in place of its label while its async callback runs.
class AsyncButton extends StatefulWidget {
  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final bool outlined;
  final Color? color;
  const AsyncButton({super.key, required this.label, required this.onPressed, this.icon, this.outlined = false, this.color});
  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool _busy = false;
  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // while it works it keeps its colours (a disabled one turns pale); more taps do nothing
    final onTap = _busy ? () {} : (widget.onPressed == null ? null : _run);
    final icon = _busy
        ? const ButtonSpinner()
        : widget.icon == null
        ? null
        : Icon(widget.icon, size: widget.label.isEmpty ? 24 : 18);
    final label = widget.label.isEmpty ? null : Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?icon,
        if (icon != null && label != null) const SizedBox(width: 8),
        // the whole label stays while busy: a narrow button shrinks it a little to fit the spinner
        if (label != null) _busy ? label : Flexible(child: label),
      ],
    );
    final child = _busy ? FittedBox(fit: BoxFit.scaleDown, child: row) : row;
    if (widget.outlined) {
      return OutlinedButton(
        onPressed: onTap,
        style: widget.color == null ? null : OutlinedButton.styleFrom(foregroundColor: widget.color),
        child: child,
      );
    }
    return FilledButton(
      onPressed: onTap,
      style: widget.color == null ? null : FilledButton.styleFrom(backgroundBuilder: plainButton, backgroundColor: widget.color),
      child: child,
    );
  }
}

/// Letter-mark logo: a store or brand without a logo image.
class LetterLogo extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  final bool circle;
  const LetterLogo(this.text, this.color, {super.key, this.size = 44, this.circle = false});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [color, Color.lerp(color, Colors.black, 0.25)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(4),
    ),
    child: Text(
      text,
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36, letterSpacing: 0.5),
    ),
  );
}

class VendorLogo extends StatelessWidget {
  final Vendor vendor;
  final double size;
  const VendorLogo(this.vendor, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    // the store's own logo (seller panel / Admin > Vendors); its initials when it has none
    if (vendor.logo.isEmpty) return LetterLogo(vendor.initials, vendor.color, size: size);
    return Container(
      width: size * ImageShapes.vendorLogo,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: context.cs.outline.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: AppImage(vendor.logo, fit: BoxFit.contain, background: Colors.white),
    );
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;
  const InfoRow(this.label, this.value, {super.key, this.bold = false, this.valueColor});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: bold ? context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800) : TextStyle(color: context.cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: (bold ? context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800) : const TextStyle(fontWeight: FontWeight.w600))
                ?.copyWith(color: valueColor),
          ),
        ),
      ],
    ),
  );
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final EdgeInsets margin;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.margin = EdgeInsets.zero});
  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Pull down from the top to load the page again, as on the home page.
/// [nested]: the list is inside tabs or a NestedScrollView, deeper down.
class PullRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  final bool nested;
  const PullRefresh({super.key, required this.onRefresh, required this.child, this.nested = false});
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: context.cs.primary,
    onRefresh: onRefresh,
    notificationPredicate: nested ? (n) => n.metrics.axis == Axis.vertical : defaultScrollNotificationPredicate,
    child: child,
  );
}

class CountBadge extends StatelessWidget {
  final int count;
  final Widget child;
  const CountBadge({super.key, required this.count, required this.child});
  @override
  Widget build(BuildContext context) =>
      Badge(isLabelVisible: count > 0, label: Text(count > 99 ? '99+' : '$count'), backgroundColor: AppColors.sale, child: child);
}

class CartIconButton extends StatelessWidget {
  final Color? color;
  const CartIconButton({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final count = context.watch<CartProvider>().count;
    return IconButton(
      tooltip: 'Cart',
      onPressed: () => context.push(const CartScreen(standalone: true)),
      icon: CountBadge(
        count: count,
        child: Icon(Icons.shopping_cart_outlined, color: color),
      ),
    );
  }
}

class SearchBarButton extends StatelessWidget {
  final VoidCallback onTap;
  final String hint;
  final double height;
  const SearchBarButton({super.key, required this.onTap, this.hint = 'Search products, brands and stores', this.height = 48});
  @override
  Widget build(BuildContext context) => Material(
    color: context.cs.surface,
    borderRadius: BorderRadius.circular(4),
    child: InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: context.cs.outline),
        ),
        child: Row(
          children: [
            Icon(Icons.search, color: context.cs.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                hint,
                style: TextStyle(color: context.cs.onSurfaceVariant),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.qr_code_scanner, color: context.cs.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    ),
  );
}

/// Pushes the login screen if needed. Returns true when the user is signed in.
Future<bool> ensureLoggedIn(BuildContext context, {String? reason}) async {
  final auth = context.read<AuthProvider>();
  if (auth.isLoggedIn) return true;
  await context.push(LoginScreen(reason: reason, popOnSuccess: true));
  return auth.isLoggedIn;
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Confirm',
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundBuilder: plainButton, backgroundColor: AppColors.danger, minimumSize: const Size(64, 44))
              : FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Responsive grid delegate for product cards.
int productGridColumns(double width) => width >= 1200 ? 5 : (width >= 900 ? 4 : (width >= 600 ? 3 : 2));

/// Height of a product card [width] wide: the picture at the product image shape
/// (ImageShapes.product, so it shows whole) plus the name, rating and price below it.
double productCardExtent(BuildContext context, double width) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final multi = context.multiVendorRead;
  final text = (multi ? 17 : 0) + 36 + 16 + 20; // store, name, rating, price lines
  return width / ImageShapes.product + 18 + 8 + 12 + text * scale.clamp(1.0, 1.6);
}

/// Product grid layout for a grid [gridWidth] wide (defaults to the screen less 16 px padding each side).
SliverGridDelegate productGridDelegate(BuildContext context, {double? gridWidth}) {
  final w = gridWidth ?? context.width - 32;
  final cols = productGridColumns(gridWidth ?? context.width);
  final cardWidth = (w - 12 * (cols - 1)) / cols;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    mainAxisExtent: productCardExtent(context, cardWidth),
  );
}
