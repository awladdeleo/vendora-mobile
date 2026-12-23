import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';
import 'order_success_screen.dart';
import '../../widgets/app_header.dart';
import '../../widgets/checkout_steps.dart';

/// Online payment. The store's gateway (SSLCommerz, bKash, PayPal…) runs on
/// the website: the app opens the signed payment link from the API in the
/// browser, then asks `GET /checkout/{batch}` whether the payment went through.
class PaymentScreen extends StatefulWidget {
  final Order order;
  const PaymentScreen({super.key, required this.order});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  Order get o => widget.order;
  bool _opened = false;
  bool _checking = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the browser: see whether the payment went through.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _opened && !_checking) {
      _check(quiet: true);
    }
  }

  Future<void> _pay() async {
    setState(() => _message = null);
    try {
      var url = o.paymentUrl;
      if (url == null) {
        // the link expires: ask for a fresh one
        final s = await context.read<OrderProvider>().paymentStatus(o);
        if (s.state == PaymentState.paid) return _done();
        url = s.paymentUrl;
      }
      if (url == null) {
        if (mounted) {
          setState(() => _message = 'This order can no longer be paid online.');
        }
        return;
      }
      o.paymentUrl = null; // single use
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      setState(() {
        _opened = ok;
        if (!ok) _message = 'Could not open the payment page.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    }
  }

  Future<void> _check({bool quiet = false}) async {
    if (o.batch.isEmpty) return;
    setState(() {
      _checking = true;
      _message = null;
    });
    try {
      final s = await context.read<OrderProvider>().paymentStatus(o);
      if (!mounted) return;
      switch (s.state) {
        case PaymentState.paid:
          return _done();
        case PaymentState.failed:
          _message = 'The payment was not completed. You can try again.';
        case PaymentState.awaitingPayment:
          if (!quiet) {
            _message =
                'We haven\'t received the payment yet. If you just paid, wait a moment and check again.';
          }
        case PaymentState.cashOnDelivery:
          _message = 'This order is cash on delivery.';
      }
    } on ApiException catch (e) {
      _message = e.message;
    }
    if (mounted) setState(() => _checking = false);
  }

  void _done() {
    o.paid = true;
    if (mounted) context.pushReplacement(OrderSuccessScreen(order: o));
  }

  Future<void> _payLater() async {
    if (await confirmDialog(
          context,
          title: 'Pay later?',
          message:
              'Your order is saved as unpaid. You can pay from the order details page.',
          confirm: 'Pay later',
        ) &&
        mounted) {
      if (o.code.contains(', ')) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        context.pushReplacement(OrderDetailScreen(order: o));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = o.payment;
    return Scaffold(
      appBar: AppHeader(
        title: Text(
          'Pay with ${m.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _payLater,
          color: AppColors.store.onHeader,
        ),
        showSearch: false,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const CheckoutSteps(current: 2),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [m.color, Color.lerp(m.color, Colors.black, 0.35)!],
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(m.icon, color: Colors.white, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        const Icon(Icons.lock, color: Colors.white70, size: 18),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Amount to pay',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      context.money(o.total),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Order ${o.code}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _opened
                      ? 'Finish the payment in your browser, then come back here. We check the result automatically.'
                      : 'You will be taken to the secure ${m.name} payment page to complete the payment.',
                  textAlign: TextAlign.center,
                ),
              ),
              if (_message != null) ...[
                const SizedBox(height: 14),
                Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ],
              const SizedBox(height: 22),
              AsyncButton(
                label: _opened
                    ? 'Open payment page again'
                    : 'Pay ${context.money(o.total)}',
                icon: Icons.open_in_new,
                onPressed: _pay,
                color: m.color,
              ),
              if (_opened) ...[
                const SizedBox(height: 10),
                AsyncButton(
                  label: _checking ? 'Checking…' : 'I have paid',
                  outlined: true,
                  icon: Icons.refresh,
                  onPressed: _checking ? null : () => _check(),
                ),
              ],
              const SizedBox(height: 10),
              TextButton(onPressed: _payLater, child: const Text('Pay later')),
              const SizedBox(height: 16),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: AppColors.success,
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Payment is handled by the gateway; the app never sees your card or PIN.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
