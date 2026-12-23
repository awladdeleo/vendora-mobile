import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils.dart';

/// Where the buyer is on the way to an order: cart, checkout, payment, done.
/// A ribbon of joined arrows, filled with the header's colours up to the
/// current step.
class CheckoutSteps extends StatelessWidget {
  final int current;
  const CheckoutSteps({super.key, required this.current});

  static const _labels = ['Cart', 'Checkout', 'Payment', 'Done'];
  static const _height = 40.0;
  static const _point = 10.0; // how far an arrow reaches into the next one
  static const _space = 3.0;

  /// The header's colour at [t], 0 at its left edge and 1 at its right.
  Color _at(double t) {
    final colors = AppColors.headerGradient.colors;
    final x = t.clamp(0.0, 1.0) * (colors.length - 1);
    final i = x.floor().clamp(0, colors.length - 2);
    return Color.lerp(colors[i], colors[i + 1], x - i)!;
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final last = _labels.length - 1;
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, box) {
          // each arrow starts inside the point of the one before it
          const overlap = _point - _space;
          final width = (box.maxWidth + overlap * last) / _labels.length;
          return Stack(
            children: [
              for (final (i, label) in _labels.indexed)
                Positioned(
                  left: i * (width - overlap),
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: Semantics(
                    label: '$label, step ${i + 1} of ${_labels.length}',
                    selected: i == current,
                    excludeSemantics: true,
                    child: ClipPath(
                      clipper: _Arrow(first: i == 0, last: i == last),
                      child: Container(
                        color: i <= current
                            ? _at(i / last)
                            : Color.alphaBlend(
                                cs.onSurface.withValues(alpha: 0.09),
                                cs.surface,
                              ),
                        alignment: Alignment.center,
                        padding: EdgeInsets.only(
                          left: i == 0 ? 4 : _point + 2,
                          right: i == last ? 4 : _point,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: i == current
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: i <= current
                                  ? AppColors.store.onHeader
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// An arrow pointing right, notched on the left for the one before it. The
/// ribbon's two ends are straight, with the app's 4px corners.
class _Arrow extends CustomClipper<Path> {
  final bool first;
  final bool last;
  const _Arrow({required this.first, required this.last});

  @override
  Path getClip(Size size) {
    const p = CheckoutSteps._point;
    final w = size.width, h = size.height;
    final arrow = Path()
      ..moveTo(0, 0)
      ..lineTo(last ? w : w - p, 0)
      ..lineTo(w, last ? 0 : h / 2)
      ..lineTo(last ? w : w - p, h)
      ..lineTo(0, h);
    if (!first) arrow.lineTo(p, h / 2);
    arrow.close();
    if (!first && !last) return arrow;
    const r = Radius.circular(4);
    return Path.combine(
      PathOperation.intersect,
      arrow,
      Path()..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: first ? r : Radius.zero,
          bottomLeft: first ? r : Radius.zero,
          topRight: last ? r : Radius.zero,
          bottomRight: last ? r : Radius.zero,
        ),
      ),
    );
  }

  @override
  bool shouldReclip(_Arrow old) => first != old.first || last != old.last;
}
