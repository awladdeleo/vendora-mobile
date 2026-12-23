import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';

class CouponsScreen extends StatelessWidget {
  const CouponsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final coupons = context.watch<CatalogProvider>().c.coupons;
    final active = coupons
        .where((c) => c.expiresAt.isAfter(DateTime.now()))
        .toList();
    final expired = coupons
        .where((c) => !c.expiresAt.isAfter(DateTime.now()))
        .toList();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppHeader(
          title: const Text('Coupons & Vouchers'),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Available (${active.length})'),
              Tab(text: 'Expired (${expired.length})'),
            ],
          ),
        ),
        body: PullRefresh(
          nested: true,
          onRefresh: () => context.read<CatalogProvider>().load(),
          child: TabBarView(
            children: [
              Paged(
                total: active.length,
                size: 10,
                builder: (context, shown) => ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: shown + (shown < active.length ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) =>
                      i < shown ? CouponTicket(active[i]) : const PageLoader(),
                ),
              ),
              expired.isEmpty
                  ? const EmptyState(
                      icon: Icons.confirmation_number_outlined,
                      title: 'Nothing here',
                      message: 'Expired coupons will appear here.',
                    )
                  : Paged(
                      total: expired.length,
                      size: 10,
                      builder: (context, shown) => ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: shown + (shown < expired.length ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => i < shown
                            ? Opacity(
                                opacity: 0.5,
                                child: CouponTicket(expired[i]),
                              )
                            : const PageLoader(),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class CouponTicket extends StatelessWidget {
  final Coupon c;
  final VoidCallback? onApply;
  const CouponTicket(this.c, {super.key, this.onApply});

  @override
  Widget build(BuildContext context) {
    final vendor = c.vendorId == null
        ? null
        : context.read<CatalogProvider>().c.vendor(c.vendorId!);
    final color = vendor?.color ?? AppColors.danger;
    final value = switch (c.type) {
      CouponType.percent => '${c.value.round()}%',
      CouponType.fixed => context.money(c.value),
      CouponType.freeShipping => 'FREE',
    };
    final days = c.expiresAt.difference(DateTime.now()).inDays;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 96,
              color: color,
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    c.type == CouponType.freeShipping ? 'SHIPPING' : 'OFF',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (vendor != null) ...[
                          VendorLogo(vendor, size: 18),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            vendor?.name ?? 'Platform voucher',
                            style: context.tt.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      c.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (c.minSpend > 0)
                          'Min. spend ${context.money(c.minSpend)}',
                        if (c.maxDiscount != null)
                          'Cap ${context.money(c.maxDiscount!)}',
                      ].join(' · '),
                      style: context.tt.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            days < 0
                                ? 'Expired'
                                : (days == 0
                                      ? 'Expires today'
                                      : 'Valid for $days days'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: days <= 3
                                  ? AppColors.danger
                                  : context.cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (onApply != null)
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            onPressed: onApply,
                            child: const Text('Apply'),
                          )
                        else
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: c.code));
                              context.snack('Code ${c.code} copied');
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: color),
                                borderRadius: BorderRadius.circular(4),
                                color: color.withValues(alpha: 0.06),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    c.code,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.copy, size: 14, color: color),
                                ],
                              ),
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
      ),
    );
  }
}
