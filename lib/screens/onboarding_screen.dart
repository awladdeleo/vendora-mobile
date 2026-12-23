import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../state/catalog_provider.dart';
import '../state/settings_provider.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'auth/login_screen.dart';
import 'auth/register_screen.dart';
import 'main_shell.dart';

/// The landing page, shown once on the first launch: the store's own logo, name,
/// colours and slider, what it offers (real numbers), and the way in.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  void _enter({Widget? then}) {
    context.read<SettingsProvider>().completeOnboarding();
    final nav = Navigator.of(context);
    nav.pushReplacement(MaterialPageRoute(builder: (_) => const MainShell()));
    if (then != null) nav.push(MaterialPageRoute(builder: (_) => then));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final cat = context.watch<CatalogProvider>();
    final c = cat.c;
    final store = AppColors.store;
    final multi = settings.multiVendor;

    final facts = <(IconData, String, String)>[
      (Icons.inventory_2_outlined, '${c.totalProducts}+', 'Products'),
      multi
          ? (Icons.storefront_outlined, '${c.vendors.length}', 'Stores')
          : (Icons.category_outlined, '${c.categoryById.length}', 'Categories'),
      (Icons.bolt_rounded, '${c.flashSales.length}', 'Live sales'),
    ];

    return Scaffold(
      body: Column(
        children: [
          // hero: the website's header colours, logo, name and tagline
          Container(
            width: double.infinity,
            decoration: BoxDecoration(gradient: AppColors.headerGradient),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const VendoraMark(size: 52),
                        const Spacer(),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: store.onHeader,
                          ),
                          onPressed: _enter,
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Welcome',
                      style: TextStyle(
                        color: store.onHeader,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      settings.storeTagline,
                      style: TextStyle(
                        color: store.onHeader.withValues(alpha: 0.85),
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              children: [
                if (c.banners.isNotEmpty)
                  _SlideShow(
                    c.banners,
                    c.slider?.aspectRatio ?? c.banners.first.aspectRatio ?? 2.4,
                  ),
                if (c.banners.isNotEmpty) const SizedBox(height: 20),
                Row(
                  children: [
                    for (var i = 0; i < facts.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _Fact(
                          icon: facts[i].$1,
                          value: facts[i].$2,
                          label: facts[i].$3,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                _Point(
                  Icons.verified_user_outlined,
                  multi ? 'Trusted sellers' : 'Shop with confidence',
                  multi
                      ? 'Every store is checked before it can sell.'
                      : 'Genuine products, straight from our shop.',
                ),
                _Point(
                  Icons.local_shipping_outlined,
                  'Tracked delivery',
                  'Follow every order from checkout to your door.',
                ),
                _Point(
                  Icons.support_agent_outlined,
                  'Help when you need it',
                  'Open a support ticket right from your account.',
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _enter,
                      child: const Text('Start shopping'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _enter(then: const LoginScreen()),
                          child: const Text('Sign in'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _enter(then: const RegisterScreen()),
                          child: const Text('Create account'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The store's own slider images, at their real shape, turning by themselves.
class _SlideShow extends StatefulWidget {
  final List<PromoBanner> slides;
  final double ratio;
  const _SlideShow(this.slides, this.ratio);
  @override
  State<_SlideShow> createState() => _SlideShowState();
}

class _SlideShowState extends State<_SlideShow> {
  final _ctrl = PageController();
  Timer? _timer;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_ctrl.hasClients || widget.slides.length < 2) return;
      _ctrl.animateToPage(
        (_i + 1) % widget.slides.length,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AspectRatio(
        aspectRatio: widget.ratio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: PageView.builder(
            controller: _ctrl,
            itemCount: widget.slides.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) =>
                AppImage(widget.slides[i].image, fit: BoxFit.cover),
          ),
        ),
      ),
      if (widget.slides.length > 1) ...[
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.slides.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _i ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == _i ? context.cs.primary : context.cs.outline,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Fact({required this.icon, required this.value, required this.label});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
    decoration: BoxDecoration(
      color: context.cs.surface,
      borderRadius: BorderRadius.circular(4),
      boxShadow: softShadow(context),
    ),
    child: Column(
      children: [
        Icon(icon, color: context.cs.primary, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: context.tt.bodySmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Point(this.icon, this.title, this.body);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.cs.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, color: context.cs.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.tt.titleSmall),
              const SizedBox(height: 2),
              Text(body, style: context.tt.bodySmall?.copyWith(height: 1.4)),
            ],
          ),
        ),
      ],
    ),
  );
}
