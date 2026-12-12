import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/catalog_provider.dart';
import '../state/settings_provider.dart';
import '../widgets/brand.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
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
    await Future.wait([catalog.load(), Future.delayed(const Duration(milliseconds: 900))]);
    if (!mounted) return;
    if (catalog.error != null) {
      setState(() => _error = catalog.error);
      return;
    }
    // vendor mode, currencies, languages and payment methods come from the store
    context.read<SettingsProvider>().applyConfig(catalog.store);
    context.read<CartProvider>().restore(catalog.c);
    context.read<AuthProvider>().refresh();
    final seen = context.read<SettingsProvider>().onboardingSeen;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, _, _) => seen ? const MainShell() : const OnboardingScreen(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _anim, curve: Curves.easeOutBack);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        child: SafeArea(
          child: Column(children: [
            const Spacer(),
            ScaleTransition(scale: curve, child: const VendoraMark(size: 96, onDark: true)),
            const SizedBox(height: 22),
            FadeTransition(
              opacity: _anim,
              child: Column(children: [
                const Text(AppConfig.appName, style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1)),
                const SizedBox(height: 6),
                Text(AppConfig.tagline, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
              ]),
            ),
            const Spacer(),
            if (_error == null)
              const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
            else
              Column(children: [
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
                  onPressed: _start,
                  child: const Text('Retry'),
                ),
              ]),
            const SizedBox(height: 48),
          ]),
        ),
      ),
    );
  }
}
