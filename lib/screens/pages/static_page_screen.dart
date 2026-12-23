import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/utils.dart';
import '../../widgets/app_header.dart';

enum StaticPage { about, privacy, terms, faq }

/// Content pages. On the backend these map to `page/{slug}`.
class StaticPageScreen extends StatelessWidget {
  final StaticPage page;
  const StaticPageScreen({super.key, required this.page});

  static const _faq = [
    (
      'How do I track my order?',
      'Go to Account → My Orders and open the order, or use "Track an order" with your order number.',
    ),
    (
      'Can I cancel an order?',
      'Orders can\'t be cancelled in the app. Please contact support: open the order and tap "Get help".',
    ),
    (
      'How do returns work?',
      'For delivered orders tap "Return / Refund", pick the items and reason. Refunds go to your original payment method.',
    ),
    (
      'Which payment methods are accepted?',
      'Cash on delivery, credit/debit cards, bKash, Nagad, PayPal and Stripe.',
    ),
    (
      'Why is shipping charged per store?',
      'In the marketplace, each store ships separately. Orders over the free-shipping threshold per store ship free.',
    ),
    (
      'How do coupons work?',
      'Apply a coupon in your cart or at checkout. Store coupons only apply to that store\'s items.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (page) {
      StaticPage.about => (
        'About us',
        '${AppConfig.appName} is a marketplace connecting shoppers with trusted independent stores and brands.\n\n'
            'We verify every seller, protect every payment, and support you from checkout to doorstep. '
            'Our mission is to make online shopping simple, fair and delightful — for customers and for the businesses that serve them.',
      ),
      StaticPage.privacy => (
        'Privacy policy',
        'We collect only the information needed to process your orders and improve your experience: your name, contact details, '
            'delivery addresses and order history.\n\nWe never sell your personal data. Payment details are handled by certified payment '
            'providers and are not stored on our servers.\n\nYou can request a copy or deletion of your data at any time from Support.',
      ),
      StaticPage.terms => (
        'Terms & conditions',
        'By using ${AppConfig.appName} you agree to provide accurate information, use the platform lawfully, and respect the policies '
            'of individual stores.\n\nPrices and availability are set by sellers and may change. Orders are contracts between you and the '
            'seller; ${AppConfig.appName} facilitates payment, delivery and dispute resolution.',
      ),
      StaticPage.faq => ('FAQ', ''),
    };
    return Scaffold(
      appBar: AppHeader(title: Text(title)),
      body: page == StaticPage.faq
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final (q, a) in _faq)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      shape: const Border(),
                      title: Text(
                        q,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [Text(a, style: const TextStyle(height: 1.5))],
                    ),
                  ),
              ],
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      body,
                      style: context.tt.bodyLarge?.copyWith(height: 1.7),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
