import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';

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
    final refunds = context.watch<OrderProvider>().refunds;
    return Scaffold(
      appBar: AppBar(title: const Text('Returns & Refunds')),
      body: refunds.isEmpty
          ? const EmptyState(icon: Icons.assignment_return_outlined, title: 'No refund requests', message: 'Requests you make from delivered orders appear here.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: refunds.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final r = refunds[i];
                return AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(r.id, style: const TextStyle(fontWeight: FontWeight.w800))),
                      StatusChip(r.status.label, r.status.color),
                    ]),
                    Text('Order ${r.orderCode} · ${fmtDate(r.date)}', style: context.tt.bodySmall),
                    const Divider(height: 20),
                    for (final it in r.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          AppImage(it.image, width: 40, height: 40, radius: 8, fit: BoxFit.contain),
                          const SizedBox(width: 10),
                          Expanded(child: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text('×${it.qty}'),
                        ]),
                      ),
                    const SizedBox(height: 6),
                    Text('Reason: ${r.reason}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(r.details, style: context.tt.bodySmall),
                    const SizedBox(height: 8),
                    InfoRow('Refund amount', context.money(r.amount), bold: true),
                  ]),
                );
              },
            ),
    );
  }
}
