import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import '../core/utils.dart';
import '../screens/flash/flash_sale_screen.dart';
import '../state/catalog_provider.dart';

/// The flash button over the tab pages, where the shopper last dragged it.
class MovableFlashButton extends StatefulWidget {
  /// The lowest it may sit: above the bars at the bottom.
  final double floor;
  const MovableFlashButton({super.key, required this.floor});
  @override
  State<MovableFlashButton> createState() => _MovableFlashButtonState();
}

class _MovableFlashButtonState extends State<MovableFlashButton> {
  static const _size = 40.0, _edge = 12.0;

  bool _left = false;
  double _lift = 0; // above the floor
  Offset? _drag; // its place (left, bottom) while the finger is on it

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _left = p.getBool('flashLeft') ?? false;
        _lift = p.getDouble('flashLift') ?? 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final right = box.maxWidth - _edge - _size;
        final top = (box.maxHeight - _size - 8).clamp(widget.floor, double.infinity);
        final rest = Offset(_left ? _edge : right, (widget.floor + _lift).clamp(widget.floor, top));
        final at = _drag ?? rest;
        return Stack(children: [
          AnimatedPositioned(
            duration: _drag == null ? const Duration(milliseconds: 220) : Duration.zero,
            curve: Curves.easeOut,
            left: at.dx,
            bottom: at.dy,
            child: GestureDetector(
              onPanStart: (_) => setState(() => _drag = rest),
              onPanUpdate: (d) => setState(() {
                final from = _drag ?? rest;
                _drag = Offset((from.dx + d.delta.dx).clamp(_edge, right), (from.dy - d.delta.dy).clamp(widget.floor, top));
              }),
              onPanEnd: (_) => _drop(box.maxWidth),
              onPanCancel: () => _drop(box.maxWidth),
              child: const FlashButton(),
            ),
          ),
        ]);
      });

  void _drop(double width) {
    final at = _drag;
    if (at == null) return;
    setState(() {
      _left = at.dx + _size / 2 < width / 2;
      _lift = at.dy - widget.floor;
      _drag = null;
    });
    SharedPreferences.getInstance().then((p) {
      p.setBool('flashLeft', _left);
      p.setDouble('flashLift', _lift);
    });
  }
}

/// Floats over the tab pages and opens the flash sales; only there while a sale is on.
class FlashButton extends StatefulWidget {
  const FlashButton({super.key});
  @override
  State<FlashButton> createState() => _FlashButtonState();
}

class _FlashButtonState extends State<FlashButton> {
  Timer? _end; // takes the button away when the last sale ends

  @override
  void dispose() {
    _end?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final live = context.watch<CatalogProvider>().c.flashSales.where((s) => s.endsAt.isAfter(now));
    _end?.cancel();
    if (live.isEmpty) return const SizedBox.shrink();
    final next = live.map((s) => s.endsAt).reduce((a, b) => a.isBefore(b) ? a : b);
    _end = Timer(next.difference(now), () => setState(() {}));

    return Semantics(
      button: true,
      label: 'Flash sales',
      child: Material(
        // see-through, so no shadow: it would show through as a grey square
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(colors: [for (final c in AppColors.headerGradient.colors) c.withValues(alpha: 0.65)])),
          child: InkWell(
            onTap: () => context.push(const FlashSalesScreen()),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.bolt_rounded, color: AppColors.store.onHeader, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
