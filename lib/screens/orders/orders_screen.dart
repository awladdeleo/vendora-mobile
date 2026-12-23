import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'order_detail_screen.dart';
import '../../widgets/app_header.dart';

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
        appBar: AppHeader(
          title: const Text('My Orders'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              for (final s in _tabs)
                Tab(
                  text: s == null
                      ? 'All (${orders.orders.length})'
                      : '${s == OrderStatus.returned ? 'Returns' : s.label} (${orders.byStatus(s).length})',
                ),
            ],
          ),
        ),
        body: orders.waiting
            ? const SkeletonList(count: 5)
            : TabBarView(
                children: [
                  for (final s in _tabs)
                    RefreshIndicator(
                      onRefresh: () => orders.load(force: true),
                      child: orders.byStatus(s).isEmpty
                          ? ListView(
                              children: [
                                SizedBox(
                                  height: 420,
                                  child: EmptyState(
                                    icon: Icons.receipt_long_outlined,
                                    title: 'No orders here',
                                    message: s == null
                                        ? 'When you place an order it will show up here.'
                                        : s == OrderStatus.returned
                                        ? 'Orders you return, or return items from, show up here.'
                                        : 'You have no ${s.label.toLowerCase()} orders.',
                                  ),
                                ),
                              ],
                            )
                          : Paged(
                              total: orders.byStatus(s).length,
                              size: 10,
                              builder: (context, shown) => ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount:
                                    shown +
                                    (shown < orders.byStatus(s).length ? 1 : 0),
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (_, i) => i < shown
                                    ? OrderCard(orders.byStatus(s)[i])
                                    : const PageLoader(),
                              ),
                            ),
                    ),
                ],
              ),
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final Order o;
  const OrderCard(this.o, {super.key});

  /// Products named on the card; the rest are counted.
  static const _shown = 3;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(14),
    onTap: () => context.push(OrderDetailScreen(order: o)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.code,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(fmtDateTime(o.date), style: context.tt.bodySmall),
                ],
              ),
            ),
            StatusChip(o.status.label, o.status.color, icon: o.status.icon),
          ],
        ),
        const Divider(height: 22),
        for (final it in o.items.take(_shown)) _ItemLine(it),
        if (o.items.length > _shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '+${o.items.length - _shown} more ${o.items.length - _shown == 1 ? 'product' : 'products'}',
              style: TextStyle(
                color: context.cs.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Total (${o.itemCount} ${o.itemCount == 1 ? 'item' : 'items'})',
                style: context.tt.bodySmall,
              ),
            ),
            Text(
              context.money(o.total),
              style: context.tt.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (!o.paid &&
            !o.payment.isCod &&
            o.status != OrderStatus.cancelled) ...[
          const SizedBox(height: 10),
          Text(
            'Awaiting payment',
            style: TextStyle(
              color: OrderStatus.pending.color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ],
    ),
  );
}

class _ItemLine extends StatelessWidget {
  final OrderItem it;
  const _ItemLine(this.it);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppImage(
          it.image,
          width: 52 * ImageShapes.product,
          height: 52,
          radius: 10,
          fit: BoxFit.cover,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                it.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  ...it.options.values,
                  '${context.money(it.price)} × ${it.qty}',
                ].join(' · '),
                style: context.tt.bodySmall,
              ),
            ],
          ),
        ),
        if (it.cancelled) ...[
          const SizedBox(width: 8),
          const StatusChip('Cancelled', AppColors.danger),
        ],
      ],
    ),
  );
}
