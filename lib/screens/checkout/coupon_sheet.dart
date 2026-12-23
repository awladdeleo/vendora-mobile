import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/cart_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../coupons/coupons_screen.dart';

Future<void> showCouponSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _CouponSheet(),
);

class _CouponSheet extends StatefulWidget {
  const _CouponSheet();
  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _apply(String code) async {
    setState(() => _error = null);
    try {
      final c = await context.read<CartProvider>().applyCoupon(code);
      if (!mounted) return;
      Navigator.pop(context);
      context.snack('Coupon ${c.code} applied');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final coupons = context
        .read<CatalogProvider>()
        .c
        .coupons
        .where((c) => c.expiresAt.isAfter(DateTime.now()))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('Apply coupon', style: context.tt.titleLarge),
            const SizedBox(height: 14),
            // the field and the button the same height; the error goes below
            // so it does not stretch the field
            SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textCapitalization: TextCapitalization.characters,
                      textAlignVertical: TextAlignVertical.center,
                      decoration: InputDecoration(
                        hintText: 'Enter coupon code',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        enabledBorder: _error == null
                            ? null
                            : OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(color: context.cs.error),
                              ),
                        prefixIcon: const Icon(
                          Icons.confirmation_number_outlined,
                        ),
                      ),
                      onSubmitted: _apply,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 100,
                    child: AsyncButton(
                      label: 'Apply',
                      onPressed: () => _apply(_ctrl.text),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  _error!,
                  style: context.tt.bodySmall?.copyWith(
                    color: context.cs.error,
                  ),
                ),
              ),
            if (coupons.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Available for you',
                style: context.tt.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              for (final c in coupons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CouponTicket(c, onApply: () => _apply(c.code)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
