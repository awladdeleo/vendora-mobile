import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  const AppImage(this.url, {super.key, this.fit = BoxFit.cover, this.radius = 0, this.width, this.height, this.background, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    final bg = background ?? (context.isDark ? const Color(0xFF20232E) : const Color(0xFFF2F3F7));
    final img = url.isEmpty
        ? _fallback(context)
        : Image.network(
            url,
            fit: fit,
            width: width,
            height: height,
            gaplessPlayback: true,
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return const _Pulse();
            },
            errorBuilder: (ctx, e, s) => _fallback(ctx),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius > 0 ? 2 : 0),
      child: Container(width: width, height: height, color: bg, padding: padding, child: img),
    );
  }

  Widget _fallback(BuildContext context) => Center(
        child: Icon(Icons.image_outlined, color: context.cs.onSurfaceVariant.withValues(alpha: 0.5), size: 28),
      );
}

class _Pulse extends StatefulWidget {
  const _Pulse();
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.4, end: 1.0).animate(_c),
        child: Container(color: context.isDark ? const Color(0xFF262A36) : const Color(0xFFE9EBF1)),
      );
}

/// Grey placeholder block for loading skeletons.
class Skeleton extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8});
  @override
  Widget build(BuildContext context) =>
      ClipRRect(borderRadius: BorderRadius.circular(2), child: SizedBox(width: width, height: height, child: const _Pulse()));
}

class RatingStars extends StatelessWidget {
  final double rating;
  final double size;
  const RatingStars(this.rating, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (i) {
          final v = rating - i;
          final icon = v >= 0.75 ? Icons.star_rounded : (v >= 0.25 ? Icons.star_half_rounded : Icons.star_outline_rounded);
          return Icon(icon, size: size, color: AppColors.star);
        }),
      );
}

class RatingInline extends StatelessWidget {
  final double rating;
  final int? count;
  final double size;
  const RatingInline(this.rating, {super.key, this.count, this.size = 13});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: size + 3, color: AppColors.star),
        const SizedBox(width: 2),
        Text(rating.toStringAsFixed(1), style: TextStyle(fontSize: size, fontWeight: FontWeight.w600)),
        if (count != null) Text(' ($count)', style: TextStyle(fontSize: size, color: context.cs.onSurfaceVariant)),
      ]);
}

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
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (flash) const Icon(Icons.bolt, size: 12, color: Colors.white),
          Text('-${percent.round()}%', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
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
    return Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 6, children: [
      Text(context.money(price),
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w800, color: showOriginal ? AppColors.accent : context.cs.onSurface)),
      if (showOriginal)
        Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: Text(context.money(original!),
              style: TextStyle(fontSize: fontSize * 0.75, color: context.cs.onSurfaceVariant, decoration: TextDecoration.lineThrough)),
        ),
    ]);
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  final Widget? trailing;
  final EdgeInsets padding;
  const SectionHeader(this.title, {super.key, this.subtitle, this.onSeeAll, this.trailing, this.padding = const EdgeInsets.fromLTRB(16, 20, 8, 10)});
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: context.tt.bodySmall),
              ],
            ]),
          ),
          ?trailing,
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('See all'), Icon(Icons.chevron_right, size: 18)]),
            ),
        ]),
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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(color: context.cs.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, size: 50, color: context.cs.primary),
            ),
            const SizedBox(height: 20),
            Text(title, style: context.tt.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message, style: context.tt.bodyMedium?.copyWith(color: context.cs.onSurfaceVariant), textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(actionLabel!))),
            ],
          ]),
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
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            width: s,
            height: s,
            child: Icon(i, size: compact ? 16 : 20, color: enabled ? context.cs.onSurface : context.cs.onSurfaceVariant.withValues(alpha: 0.4)),
          ),
        );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: context.cs.outline), borderRadius: BorderRadius.circular(2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.remove, value > min, () => onChanged(value - 1)),
        SizedBox(
          width: compact ? 28 : 36,
          child: Text('$value', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15)),
        ),
        btn(Icons.add, value < max, () => onChanged(value + 1)),
      ]),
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
          decoration: BoxDecoration(
            color: widget.light ? Colors.white : const Color(0xFF1D2939),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Text(s,
              style: TextStyle(
                color: widget.light ? AppColors.accent : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: widget.size,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        );
    final sep = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Text(':', style: TextStyle(fontWeight: FontWeight.w800, color: widget.light ? Colors.white : context.cs.onSurface)),
    );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (days > 0) ...[box('${days}d'), sep],
      box(parts[0]),
      sep,
      box(parts[1]),
      sep,
      box(parts[2]),
    ]);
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
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(2)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12))),
        ]),
      );
}

/// Filled button that shows a spinner while its async callback runs.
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
    final onTap = (widget.onPressed == null || _busy) ? null : _run;
    final child = _busy
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: widget.outlined ? context.cs.primary : Colors.white),
          )
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.icon != null) Icon(widget.icon, size: widget.label.isEmpty ? 26 : 20),
            if (widget.icon != null && widget.label.isNotEmpty) const SizedBox(width: 8),
            if (widget.label.isNotEmpty) Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
          ]);
    if (widget.outlined) {
      return OutlinedButton(
        onPressed: onTap,
        style: widget.color == null ? null : OutlinedButton.styleFrom(foregroundColor: widget.color),
        child: child,
      );
    }
    return FilledButton(
      onPressed: onTap,
      style: widget.color == null ? null : FilledButton.styleFrom(backgroundColor: widget.color),
      child: child,
    );
  }
}

/// Letter-mark logo used for stores and brands.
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
          gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.25)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(2),
        ),
        child: Text(text, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36, letterSpacing: 0.5)),
      );
}

class VendorLogo extends StatelessWidget {
  final Vendor vendor;
  final double size;
  const VendorLogo(this.vendor, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => LetterLogo(vendor.initials, vendor.color, size: size);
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
        child: Row(children: [
          Expanded(
            child: Text(label,
                style: bold ? context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800) : TextStyle(color: context.cs.onSurfaceVariant)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                style: (bold ? context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800) : const TextStyle(fontWeight: FontWeight.w600))
                    ?.copyWith(color: valueColor)),
          ),
        ]),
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
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class CountBadge extends StatelessWidget {
  final int count;
  final Widget child;
  const CountBadge({super.key, required this.count, required this.child});
  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        backgroundColor: AppColors.accent,
        child: child,
      );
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
      icon: CountBadge(count: count, child: Icon(Icons.shopping_cart_outlined, color: color)),
    );
  }
}

class SearchBarButton extends StatelessWidget {
  final VoidCallback onTap;
  final String hint;
  const SearchBarButton({super.key, required this.onTap, this.hint = 'Search products, brands and stores'});
  @override
  Widget build(BuildContext context) => Material(
        color: context.cs.surface,
        borderRadius: BorderRadius.circular(2),
        child: InkWell(
          borderRadius: BorderRadius.circular(2),
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), border: Border.all(color: context.cs.outline)),
            child: Row(children: [
              Icon(Icons.search, color: context.cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(child: Text(hint, style: TextStyle(color: context.cs.onSurfaceVariant), overflow: TextOverflow.ellipsis)),
              Icon(Icons.qr_code_scanner, color: context.cs.onSurfaceVariant, size: 20),
            ]),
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

Future<bool> confirmDialog(BuildContext context, {required String title, required String message, String confirm = 'Confirm', bool destructive = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size(64, 44)) : FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Responsive grid delegate for product cards.
SliverGridDelegate productGridDelegate(BuildContext context) {
  final w = context.width;
  final cols = w >= 1200 ? 5 : (w >= 900 ? 4 : (w >= 600 ? 3 : 2));
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: 0.58,
  );
}
