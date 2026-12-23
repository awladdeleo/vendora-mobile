import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/catalog_provider.dart';
import '../state/settings_provider.dart';
import '../widgets/common.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../widgets/brand.dart';

/// The flash screen: the logo on the header gradient while the store loads, then
/// the home page (or the landing page on the first launch).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    // Defer until after the first frame: catalog.load() notifies listeners,
    // which is not allowed while the widget tree is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    setState(() => _error = null);
    final catalog = context.read<CatalogProvider>();
    final shown = Stopwatch()..start();
    await catalog.load();
    if (!mounted) return;
    if (catalog.error != null) {
      setState(() => _error = catalog.error);
      return;
    }
    // vendor mode, currencies, languages and payment methods come from the store
    // applied here so this screen already shows the store's logo and tagline
    context.read<SettingsProvider>().applyConfig(catalog.store);
    // long enough to be read, even when the store answers at once
    final left = const Duration(milliseconds: 1800) - shown.elapsed;
    await Future.delayed(
      left < const Duration(milliseconds: 1200)
          ? const Duration(milliseconds: 1200)
          : left,
    );
    if (!mounted) return;
    final cart = context.read<CartProvider>();
    await catalog.ensure(cart.savedIds);
    if (!mounted) return;
    cart.restore(catalog.c);
    context.read<AuthProvider>().refresh();
    final seen = context.read<SettingsProvider>().onboardingSeen;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) =>
            seen ? const MainShell() : const OnboardingScreen(),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.wifi_off_rounded,
          title: "Can't reach the store",
          message: _error!,
          actionLabel: 'Try again',
          onAction: _start,
        ),
      );
    }
    final settings = context.watch<SettingsProvider>();
    final on = AppColors.store.onHeader;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(gradient: AppColors.headerGradient),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  // the logo in the middle, the hopping icons at the bottom
                  Positioned.fill(
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutBack,
                        builder: (_, t, child) => Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.7 + 0.3 * t,
                            child: child,
                          ),
                        ),
                        // the logo itself is what sits in the middle; the tagline hangs below it
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            const _Pulse(child: VendoraMark(size: 136)),
                            Positioned(
                              top: 136 + 16,
                              left: -(box.maxWidth - 64 - 136) / 2,
                              right: -(box.maxWidth - 64 - 136) / 2,
                              child: Text(
                                settings.storeTagline,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: on,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Center(child: _SwingTag()),
                  ),
                  const Positioned(
                    bottom: 20,
                    left: 0,
                    right: 0,
                    child: Center(child: _HopIcons()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Category emoji (phone, clothes, shoes, audio, watch, gift) in glass tiles, hopping one after another in a wave.
class _HopIcons extends StatefulWidget {
  const _HopIcons();
  @override
  State<_HopIcons> createState() => _HopIconsState();
}

class _HopIconsState extends State<_HopIcons>
    with SingleTickerProviderStateMixin {
  static const _seconds = 1.2;
  static const _emoji = ['📱', '👕', '👟', '🎧', '⌚', '🎁'];
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64, // room for the hop
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, e) in _emoji.indexed) ...[
            if (i > 0) const SizedBox(width: 9),
            _tile(
              e,
              (((_c.value * _seconds - i * 0.12) / _seconds) % 1 + 1) % 1,
            ),
          ],
        ],
      ),
    ),
  );

  /// [p] runs 0..1 through one hop: up and down in the first 60%, then a rest.
  Widget _tile(String emoji, double p) {
    final hop = p < 0.6 ? math.sin(math.pi * p / 0.6) : 0.0;
    return Transform.translate(
      offset: Offset(0, -16 * hop),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2 + 0.22 * hop),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 20, height: 1)),
      ),
    );
  }
}

/// A price tag hanging on a string from the top edge, swinging like a pendulum.
class _SwingTag extends StatefulWidget {
  const _SwingTag();
  @override
  State<_SwingTag> createState() => _SwingTagState();
}

class _SwingTagState extends State<_SwingTag>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.primaryDark;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.rotate(
        angle: 0.245 * math.sin(2 * math.pi * _c.value), // about 14 degrees
        alignment: Alignment.topCenter,
        child: child,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 2, height: 50, color: Colors.white70),
          Container(
            width: 104,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8),
                bottom: Radius.circular(12),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'HELLO',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'Welcome!',
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Slow breathing: the child swells a little and settles back, over and over.
class _Pulse extends StatefulWidget {
  final Widget child;
  const _Pulse({required this.child});
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: 1.0,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
