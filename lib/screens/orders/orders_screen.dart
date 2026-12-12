import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  final OrderStatus? initial;
  const OrdersScreen({super.key, this.initial});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _tabs = <OrderStatus?>[null, ...OrderStatus.values];

  @override
  void initState() {
    super.initState();
    context.read<OrderProvider>().load();
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>();
    return DefaultTabController(
      length: _tabs.length,
      initialIndex: _tabs.indexOf(widget.initial),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Orders'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              for (final s in _tabs)
                Tab(text: s == null ? 'All (${orders.orders.length})' : '${s.label} (${orders.byStatus(s).length})'),
            ],
          ),
        ),
        body: orders.loading && !orders.loaded
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [
                for (final s in _tabs)
                  RefreshIndicator(
                    onRefresh: () => orders.load(force: true),
                    child: orders.byStatus(s).isEmpty
                        ? ListView(children: [
                            SizedBox(
                              height: 420,
                              child: EmptyState(
                                icon: Icons.receipt_long_outlined,
                                title: 'No orders here',
                                message: s == null ? 'When you place an order it will show up here.' : 'You have no ${s.label.toLowerCase()} orders.',
                              ),
                            ),
                          ])
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: orders.byStatus(s).length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (_, i) => OrderCard(orders.byStatus(s)[i]),
                          ),
                  ),
              ]),
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final Order o;
  const OrderCard(this.o, {super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(14),
        onTap: () => context.push(OrderDetailScreen(order: o)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.code, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(fmtDateTime(o.date), style: context.tt.bodySmall),
              ]),
            ),
            StatusChip(o.status.label, o.status.color, icon: o.status.icon),
          ]),
          const Divider(height: 22),
          Row(children: [
            for (final it in o.items.take(4))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AppImage(it.image, width: 52, height: 52, radius: 10, fit: BoxFit.contain, padding: const EdgeInsets.all(2)),
              ),
            if (o.items.length > 4)
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: context.cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(2)),
                child: Text('+${o.items.length - 4}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${o.itemCount} items', style: context.tt.bodySmall),
              Text(context.money(o.total), style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ]),
          if (!o.paid && !o.payment.isCod && o.status != OrderStatus.cancelled) ...[
            const SizedBox(height: 10),
            Text('Awaiting payment', style: TextStyle(color: OrderStatus.pending.color, fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ]),
      );
}
