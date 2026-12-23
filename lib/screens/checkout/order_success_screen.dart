import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';
import '../orders/orders_screen.dart';
import '../../widgets/app_header.dart';
import '../../widgets/checkout_steps.dart';

class OrderSuccessScreen extends StatefulWidget {
  final Order order;
  const OrderSuccessScreen({super.key, required this.order});
  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return Scaffold(
      appBar: const AppHeader(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                const CheckoutSteps(current: 3),
                const SizedBox(height: 24),
                ScaleTransition(
                  scale: CurvedAnimation(
                    parent: _anim,
                    curve: Curves.elasticOut,
                  ),
                  child: Center(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 52,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Order placed!',
                  textAlign: TextAlign.center,
                  style: context.tt.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  o.paid
                      ? 'Payment received. We\'ve sent a confirmation to your email.'
                      : 'Thank you! Please keep ${context.money(o.total)} ready for cash on delivery.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.cs.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        InfoRow(
                          o.code.contains(', ') ? 'Orders' : 'Order number',
                          o.code,
                        ),
                        InfoRow('Date', fmtDateTime(o.date)),
                        InfoRow('Items', '${o.itemCount}'),
                        InfoRow('Payment', o.payment.name),
                        InfoRow(
                          'Status',
                          o.paid ? 'Paid' : 'Unpaid',
                          valueColor: o.paid
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                        const Divider(height: 20),
                        InfoRow('Total', context.money(o.total), bold: true),
                      ],
                    ),
                  ),
                ),
                if (o.code.contains(', '))
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Your items come from different stores, so they were split into separate orders.',
                      style: context.tt.bodySmall,
                    ),
                  ),
                const SizedBox(height: 28),
                FilledButton(
                  // one checkout across several stores makes several orders
                  onPressed: () => context.pushReplacement(
                    o.code.contains(', ')
                        ? const OrdersScreen()
                        : OrderDetailScreen(order: o),
                  ),
                  child: const Text('Track my order'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('Continue shopping'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
