import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/utils.dart';
import '../state/settings_provider.dart';
import 'main_shell.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Page {
  final IconData icon;
  final String title;
  final String body;
  final Gradient gradient;
  const _Page(this.icon, this.title, this.body, this.gradient);
}

const _pages = [
  _Page(Icons.storefront_rounded, 'Thousands of stores,\none app',
      'Discover products from verified sellers across fashion, electronics, beauty, home and groceries.', AppColors.brandGradient),
  _Page(Icons.bolt_rounded, 'Flash deals every day',
      'Grab limited-time offers, store coupons and bulk discounts before they are gone.', AppColors.saleGradient),
  _Page(Icons.local_shipping_rounded, 'Fast, tracked delivery',
      'Pay your way — card, wallet or cash on delivery — and follow every order to your door.',
      LinearGradient(colors: [Color(0xFF12B76A), Color(0xFF0E9384)])),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _i = 0;

  void _finish() {
    context.read<SettingsProvider>().completeOnboarding();
    context.pushReplacement(const MainShell());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _i == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _finish, child: const Text('Skip'))),
          Expanded(
            child: PageView.builder(
              controller: _ctrl,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) {
                final p = _pages[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(gradient: p.gradient, borderRadius: BorderRadius.circular(2)),
                      child: Stack(alignment: Alignment.center, children: [
                        Positioned(top: 22, right: 26, child: _Dot(18)),
                        Positioned(bottom: 30, left: 24, child: _Dot(12)),
                        Positioned(top: 50, left: 36, child: _Dot(8)),
                        Icon(p.icon, size: 100, color: Colors.white),
                      ]),
                    ),
                    const SizedBox(height: 48),
                    Text(p.title, textAlign: TextAlign.center, style: context.tt.headlineSmall),
                    const SizedBox(height: 14),
                    Text(p.body, textAlign: TextAlign.center, style: context.tt.bodyLarge?.copyWith(color: context.cs.onSurfaceVariant, height: 1.5)),
                  ]),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Row(children: [
              Row(
                children: List.generate(
                  _pages.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.only(right: 6),
                    width: i == _i ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _i ? context.cs.primary : context.cs.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: last ? _finish : () => _ctrl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(last ? 'Get started' : 'Next')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final double s;
  const _Dot(this.s);
  @override
  Widget build(BuildContext context) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.4), shape: BoxShape.circle),
      );
}
