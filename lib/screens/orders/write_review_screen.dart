import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_picker.dart';

/// Reviews a delivered item in the website's three parts: the product, its
/// seller (a marketplace only) and the delivery.
class WriteReviewScreen extends StatefulWidget {
  final Order order;
  final OrderItem item;
  const WriteReviewScreen({super.key, required this.order, required this.item});
  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  int _product = 5;
  int _delivery = 5;
  SellerMood _seller = SellerMood.positive;
  final _productText = TextEditingController();
  final _sellerText = TextEditingController();
  final _deliveryText = TextEditingController();
  List<Uint8List> _photos = [];
  bool _anonymous = false;

  @override
  void dispose() {
    _productText.dispose();
    _sellerText.dispose();
    _deliveryText.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final review = ReviewDraft(
      productRating: _product,
      productText: _productText.text,
      photos: List.of(_photos),
      seller: context.multiVendorRead ? _seller : null,
      sellerText: _sellerText.text,
      deliveryRating: _delivery,
      deliveryText: _deliveryText.text,
      anonymous: _anonymous,
    );
    try {
      await context.read<OrderProvider>().review(
        widget.order,
        widget.item,
        review,
      );
    } on ApiException catch (e) {
      if (mounted) context.snack(e.message, error: true);
      return;
    }
    if (!mounted) return;
    context.snack('Thank you! Your review has been submitted.');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final c = context.read<CatalogProvider>().c;
    final vendor = c.vendor(it.vendorId);
    final delivery = widget.order.delivery;
    // a courier's logo, or the shop's own when it delivered itself
    final courierLogo = delivery?.partnerLogo ?? '';
    final ownLogo = delivery != null && delivery.inHouse && courierLogo.isEmpty;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppHeader(title: const Text('Write a review')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _Part(
            leading: AppImage(
              it.image,
              width: 48 * ImageShapes.product,
              height: 48,
              radius: 4,
              fit: BoxFit.cover,
            ),
            title: it.name,
            subtitle: it.options.values.join(', '),
            label: 'Rate this product',
            rating: _Stars(
              key: const ValueKey('product-stars'),
              value: _product,
              onChanged: (v) => setState(() => _product = v),
            ),
            controller: _productText,
            hint: 'What do you think of this product?',
            extra: [
              gap,
              _Label('Photos (up to ${ReviewDraft.maxPhotos})'),
              const SizedBox(height: 8),
              PhotoPicker(
                photos: _photos,
                max: ReviewDraft.maxPhotos,
                onChanged: (v) => setState(() => _photos = v),
              ),
            ],
          ),
          if (context.multiVendor) ...[
            gap,
            _Part(
              leading: vendor == null
                  ? const _PartIcon(Icons.storefront_outlined)
                  : VendorLogo(vendor, size: 40),
              title: 'Seller',
              subtitle: vendor == null ? '' : 'Sold by ${vendor.name}',
              label: 'Rate your seller',
              rating: _Faces(
                value: _seller,
                onChanged: (v) => setState(() => _seller = v),
              ),
              controller: _sellerText,
              hint: 'How was your overall experience with the seller?',
            ),
          ],
          gap,
          _Part(
            leading: courierLogo.isNotEmpty
                ? _Logo(courierLogo)
                : ownLogo && c.config.logo.isNotEmpty
                // the store logo is made for the header: shown on its colours
                ? _Logo(c.config.logo, onHeader: true)
                : const _PartIcon(Icons.local_shipping_outlined),
            title: 'Delivery',
            subtitle: delivery == null || delivery.partner.isEmpty
                ? ''
                : 'By ${delivery.partner}',
            label: 'Rate the delivery service',
            rating: _Stars(
              key: const ValueKey('delivery-stars'),
              value: _delivery,
              onChanged: (v) => setState(() => _delivery = v),
            ),
            controller: _deliveryText,
            hint: 'How was your overall delivery experience?',
          ),
          gap,
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: const Text('Submit as anonymous'),
              value: _anonymous,
              onChanged: (v) => setState(() => _anonymous = v),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: AsyncButton(
            label: 'Submit review',
            icon: Icons.send_outlined,
            onPressed: _submit,
          ),
        ),
      ),
    );
  }
}

/// One of the three things to rate: what it is, the rating and a comment.
class _Part extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final String label;
  final Widget rating;
  final TextEditingController controller;
  final String hint;
  final List<Widget> extra;
  const _Part({
    required this.leading,
    required this.title,
    this.subtitle = '',
    required this.label,
    required this.rating,
    required this.controller,
    required this.hint,
    this.extra = const [],
  });

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Label(label),
              const SizedBox(height: 4),
              rating,
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                // the limit is far off: no counter under every box
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                decoration: InputDecoration(hintText: hint),
              ),
              ...extra,
            ],
          ),
        ),
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
  );
}

class _PartIcon extends StatelessWidget {
  final IconData icon;
  const _PartIcon(this.icon);
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: context.cs.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Icon(icon, color: context.cs.primary, size: 22),
  );
}

/// A delivery partner's logo, in the same box as a store's.
class _Logo extends StatelessWidget {
  final String url;
  final bool onHeader;
  const _Logo(this.url, {this.onHeader = false});
  @override
  Widget build(BuildContext context) => Container(
    width: 40 * ImageShapes.vendorLogo,
    height: 40,
    padding: onHeader ? const EdgeInsets.all(5) : null,
    decoration: BoxDecoration(
      color: onHeader ? null : Colors.white,
      gradient: onHeader ? AppColors.headerGradient : null,
      borderRadius: BorderRadius.circular(4),
      border: onHeader
          ? null
          : Border.all(color: context.cs.outline.withValues(alpha: 0.6)),
    ),
    clipBehavior: Clip.antiAlias,
    child: AppImage(
      url,
      fit: BoxFit.contain,
      background: onHeader ? Colors.transparent : Colors.white,
    ),
  );
}

/// The word for the rating, at the end of its row.
class _Word extends StatelessWidget {
  final String text;
  final Color color;
  const _Word(this.text, this.color);
  @override
  Widget build(BuildContext context) => Expanded(
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: FontWeight.w700, color: color),
    ),
  );
}

class _Stars extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _Stars({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          tooltip: '$i of 5',
          isSelected: i <= value,
          iconSize: 32,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 42, height: 44),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => onChanged(i),
          icon: Icon(
            Icons.star,
            color: i <= value
                ? AppColors.star
                : context.cs.onSurface.withValues(alpha: 0.16),
          ),
        ),
      const SizedBox(width: 10),
      _Word(ReviewDraft.words[value - 1], AppColors.star),
    ],
  );
}

class _Faces extends StatelessWidget {
  final SellerMood value;
  final ValueChanged<SellerMood> onChanged;
  const _Faces({required this.value, required this.onChanged});

  // the website's colours
  static const _looks = {
    SellerMood.negative: (
      Icons.sentiment_dissatisfied_outlined,
      Color(0xFFDC2626),
    ),
    SellerMood.neutral: (Icons.sentiment_neutral_outlined, Color(0xFFF59E0B)),
    SellerMood.positive: (
      Icons.sentiment_satisfied_outlined,
      Color(0xFF16A34A),
    ),
  };

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final MapEntry(key: mood, value: (icon, color)) in _looks.entries)
        IconButton(
          tooltip: mood.label,
          isSelected: mood == value,
          iconSize: 38,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 52, height: 48),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => onChanged(mood),
          icon: Icon(
            icon,
            color: mood == value
                ? color
                : context.cs.onSurface.withValues(alpha: 0.28),
          ),
        ),
      const SizedBox(width: 10),
      _Word(value.label, _looks[value]!.$2),
    ],
  );
}
