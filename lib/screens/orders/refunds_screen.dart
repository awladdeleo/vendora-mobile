import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../widgets/paged.dart';
import '../../core/utils.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';
import 'refund_detail_screen.dart';

class RefundsScreen extends StatefulWidget {
  const RefundsScreen({super.key});
  @override
  State<RefundsScreen> createState() => _RefundsScreenState();
}

class _RefundsScreenState extends State<RefundsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<OrderProvider>().load();
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>();
    final refunds = orders.refunds;
    return Scaffold(
      appBar: AppHeader(title: const Text('Returns & Refunds')),
      body: PullRefresh(
        onRefresh: () => context.read<OrderProvider>().load(force: true),
        child: orders.waiting
            ? const SkeletonList(count: 4, leading: 0)
            : refunds.isEmpty
            ? const EmptyState(
                icon: Icons.assignment_return_outlined,
                title: 'No refund requests',
                message: 'Requests you make from delivered orders appear here.',
              )
            : Paged(
                total: refunds.length,
                size: 10,
                builder: (context, shown) => ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: shown + (shown < refunds.length ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    if (i >= shown) return const PageLoader();
                    final r = refunds[i];
                    return AppCard(
                      onTap: () => context.push(RefundDetailScreen(refund: r)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Return #${r.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusChip(r.status.label, r.status.color),
                            ],
                          ),
                          Text(
                            'Order ${r.orderCode} · ${fmtDate(r.date)}',
                            style: context.tt.bodySmall,
                          ),
                          const Divider(height: 20),
                          for (final it in r.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  AppImage(
                                    it.image,
                                    width: 40 * ImageShapes.product,
                                    height: 40,
                                    radius: 8,
                                    fit: BoxFit.cover,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      it.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text('×${it.qty}'),
                                ],
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            'Reason: ${r.reason}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(r.details, style: context.tt.bodySmall),
                          const SizedBox(height: 8),
                          InfoRow(
                            r.amountDecided
                                ? 'Refund amount'
                                : 'Estimated refund',
                            context.money(r.amount),
                            bold: true,
                          ),
                          if (r.withShipping)
                            Text(
                              'Includes ${context.money(r.shipping)} shipping',
                              style: context.tt.bodySmall,
                            ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'View details ›',
                              style: TextStyle(
                                color: context.cs.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
