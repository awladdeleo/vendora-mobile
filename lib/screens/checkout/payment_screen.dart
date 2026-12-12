import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';
import 'order_success_screen.dart';

/// Simulated payment gateway step for online payment methods.
/// Replace with the real gateway SDK / web checkout (SSLCommerz, Stripe, bKash…)
/// using the backend `payment.php` routes.
class PaymentScreen extends StatefulWidget {
  final Order order;
  const PaymentScreen({super.key, required this.order});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _form = GlobalKey<FormState>();
  final _card = TextEditingController();
  final _exp = TextEditingController();
  final _cvc = TextEditingController();
  final _name = TextEditingController();
  final _wallet = TextEditingController();
  final _pin = TextEditingController();

  Order get o => widget.order;
  bool get _isCard => o.payment.id == 'card' || o.payment.id == 'stripe';
  bool get _isWallet => o.payment.id == 'bkash' || o.payment.id == 'nagad';

  @override
  void dispose() {
    for (final c in [_card, _exp, _cvc, _name, _wallet, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pay() async {
    if (!_form.currentState!.validate()) return;
    await context.read<OrderProvider>().pay(o);
    if (!mounted) return;
    context.pushReplacement(OrderSuccessScreen(order: o));
  }

  Future<void> _payLater() async {
    if (await confirmDialog(context,
            title: 'Pay later?', message: 'Your order is saved as unpaid. You can pay from the order details page.', confirm: 'Pay later') &&
        mounted) {
      context.pushReplacement(OrderDetailScreen(order: o));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = o.payment;
    return Scaffold(
      appBar: AppBar(
        title: Text('Pay with ${m.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: _payLater),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [m.color, Color.lerp(m.color, Colors.black, 0.35)!]),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(m.icon, color: Colors.white, size: 28),
                    const SizedBox(width: 10),
                    Expanded(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))),
                    const Icon(Icons.lock, color: Colors.white70, size: 18),
                  ]),
                  const SizedBox(height: 22),
                  Text('Amount to pay', style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                  Text(context.money(o.total), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('Order ${o.code}', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
                ]),
              ),
              const SizedBox(height: 24),
              if (_isCard) ...[
                TextFormField(
                  controller: _card,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16), _CardFormatter()],
                  decoration: const InputDecoration(labelText: 'Card number', hintText: '4242 4242 4242 4242', prefixIcon: Icon(Icons.credit_card)),
                  validator: (v) => (v ?? '').replaceAll(' ', '').length < 15 ? 'Enter a valid card number' : null,
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _exp,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Expiry', hintText: 'MM/YY'),
                      validator: (v) => RegExp(r'^\d{2}/\d{2}$').hasMatch(v ?? '') ? null : 'MM/YY',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cvc,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                      decoration: const InputDecoration(labelText: 'CVC'),
                      validator: (v) => (v ?? '').length < 3 ? 'Invalid' : null,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Name on card'),
                  validator: (v) => validateRequired(v, 'Name'),
                ),
              ] else if (_isWallet) ...[
                TextFormField(
                  controller: _wallet,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: '${m.name} account number', hintText: '01XXXXXXXXX', prefixIcon: const Icon(Icons.phone_android)),
                  validator: validatePhone,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pin,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                  decoration: const InputDecoration(labelText: 'PIN', prefixIcon: Icon(Icons.pin_outlined)),
                  validator: (v) => (v ?? '').length < 4 ? 'Enter your PIN' : null,
                ),
              ] else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: context.cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(2)),
                  child: Text('You will be redirected to ${m.name} to complete the payment securely.', textAlign: TextAlign.center),
                ),
              const SizedBox(height: 10),
              Text('Demo gateway — no real payment is made. Enter any valid-looking details.',
                  textAlign: TextAlign.center, style: context.tt.bodySmall),
              const SizedBox(height: 22),
              AsyncButton(label: 'Pay ${context.money(o.total)}', icon: Icons.lock_outline, onPressed: _pay, color: m.color),
              const SizedBox(height: 10),
              TextButton(onPressed: _payLater, child: const Text('Pay later')),
              const SizedBox(height: 16),
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.verified_user_outlined, size: 16, color: AppColors.success),
                SizedBox(width: 6),
                Flexible(child: Text('PCI-DSS compliant · 3-D Secure', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CardFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(' ', '');
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) b.write(' ');
      b.write(digits[i]);
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
