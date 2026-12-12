import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'refunds_screen.dart';

class RefundRequestScreen extends StatefulWidget {
  final Order order;
  const RefundRequestScreen({super.key, required this.order});
  @override
  State<RefundRequestScreen> createState() => _RefundRequestScreenState();
}

class _RefundRequestScreenState extends State<RefundRequestScreen> {
  static const _reasons = ['Item damaged', 'Wrong item received', 'Item not as described', 'Missing parts', 'Quality issue', 'Changed my mind'];
  final _selected = <OrderItem>{};
  String? _reason;
  final _details = TextEditingController();
  int _photos = 0;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selected.isEmpty) return context.snack('Select at least one item', error: true);
    if (_reason == null) return context.snack('Choose a reason', error: true);
    if (_details.text.trim().length < 10) return context.snack('Please describe the issue (min. 10 characters)', error: true);
    final r = await context.read<OrderProvider>().requestRefund(widget.order, _selected.toList(), _reason!, _details.text.trim(), _photos);
    if (!mounted) return;
    context.snack('Refund request ${r.id} submitted');
    context.pushReplacement(const RefundsScreen());
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.order.items.where((i) => !i.refundRequested).toList();
    final amount = _selected.fold<double>(0, (s, i) => s + i.total);
    return Scaffold(
      appBar: AppBar(title: const Text('Request refund')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Select items', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final it in items)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: CheckboxListTile(
              value: _selected.contains(it),
              onChanged: (v) => setState(() => v! ? _selected.add(it) : _selected.remove(it)),
              secondary: AppImage(it.image, width: 48, height: 48, radius: 8, fit: BoxFit.contain),
              title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${it.qty} × ${context.money(it.price)}'),
            ),
          ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _reason,
          decoration: const InputDecoration(labelText: 'Reason'),
          items: [for (final r in _reasons) DropdownMenuItem(value: r, child: Text(r))],
          onChanged: (v) => setState(() => _reason = v),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _details,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Describe the problem', alignLabelWithHint: true),
        ),
        const SizedBox(height: 14),
        Text('Photos (optional)', style: context.tt.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (var i = 0; i < _photos; i++)
            Stack(children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: context.cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(2)),
                child: const Icon(Icons.image_outlined),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: InkWell(onTap: () => setState(() => _photos--), child: const Icon(Icons.cancel, size: 20)),
              ),
            ]),
          if (_photos < 5)
            InkWell(
              onTap: () => setState(() => _photos++),
              borderRadius: BorderRadius.circular(2),
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(border: Border.all(color: context.cs.outline), borderRadius: BorderRadius.circular(2)),
                child: const Icon(Icons.add_a_photo_outlined),
              ),
            ),
        ]),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: InfoRow('Estimated refund', context.money(amount), bold: true),
          ),
        ),
        const SizedBox(height: 8),
        Text('Refunds go back to your original payment method within 5-7 business days after the seller approves.', style: context.tt.bodySmall),
        const SizedBox(height: 20),
        AsyncButton(label: 'Submit request', onPressed: _submit),
      ]),
    );
  }
}
