import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'order_detail_screen.dart';

/// Guest-friendly order tracking by order number + email/phone.
class TrackOrderScreen extends StatefulWidget {
  const TrackOrderScreen({super.key});
  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController(text: 'ORD-20261208-4471');
  final _contact = TextEditingController(text: 'demo@vendora.com');
  Order? _result;
  bool _searched = false;

  @override
  void dispose() {
    _code.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _track() async {
    if (!_form.currentState!.validate()) return;
    final o = await context.read<OrderProvider>().track(_code.text, _contact.text);
    if (!mounted) return;
    setState(() {
      _result = o;
      _searched = true;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Track order')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _form,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Icon(Icons.local_shipping_outlined, color: context.cs.primary, size: 30),
                        const SizedBox(width: 10),
                        Expanded(child: Text('Where is my order?', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                      ]),
                      const SizedBox(height: 6),
                      Text('Enter your order number and the email or phone used at checkout.', style: context.tt.bodySmall),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _code,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Order number', prefixIcon: Icon(Icons.tag)),
                        validator: (v) => validateRequired(v, 'Order number'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _contact,
                        decoration: const InputDecoration(labelText: 'Email or phone', prefixIcon: Icon(Icons.alternate_email)),
                        validator: (v) => validateRequired(v, 'Email or phone'),
                      ),
                      const SizedBox(height: 16),
                      AsyncButton(label: 'Track', icon: Icons.search, onPressed: _track),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_searched && _result == null)
                const EmptyState(icon: Icons.search_off, title: 'Order not found', message: 'Check the order number and try again.'),
              if (_result != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(_result!.code, style: const TextStyle(fontWeight: FontWeight.w800))),
                        StatusChip(_result!.status.label, _result!.status.color, icon: _result!.status.icon),
                      ]),
                      if (_result!.trackingNumber != null) Text('Courier tracking: ${_result!.trackingNumber}', style: context.tt.bodySmall),
                      const SizedBox(height: 16),
                      OrderTimeline(_result!),
                      OutlinedButton(onPressed: () => context.push(OrderDetailScreen(order: _result!)), child: const Text('View full details')),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      );
}
