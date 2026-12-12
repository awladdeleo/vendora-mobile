import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/account_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'ticket_detail_screen.dart';

class TicketCreateScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialCategory;
  final String? orderCode;
  const TicketCreateScreen({super.key, this.initialSubject, this.initialCategory, this.orderCode});
  @override
  State<TicketCreateScreen> createState() => _TicketCreateScreenState();
}

class _TicketCreateScreenState extends State<TicketCreateScreen> {
  static const _categories = ['Order', 'Payment', 'Product', 'Shipping', 'Account', 'Other'];
  final _form = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.initialSubject);
  final _message = TextEditingController();
  late String _category = widget.initialCategory ?? 'Order';
  String _priority = 'Medium';
  late String? _order = widget.orderCode;
  int _attachments = 0;

  @override
  void initState() {
    super.initState();
    context.read<OrderProvider>().load();
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final t = await context.read<AccountProvider>().createTicket(
          subject: _subject.text.trim(),
          category: _category,
          priority: _priority,
          orderCode: _order,
          message: _message.text.trim(),
          author: context.read<AuthProvider>().user?.name ?? 'You',
        );
    if (!mounted) return;
    context.snack('Ticket ${t.id} created. We usually reply within a few hours.');
    context.pushReplacement(TicketDetailScreen(ticket: t));
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>().orders;
    return Scaffold(
      appBar: AppBar(title: const Text('New support ticket')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              TextFormField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Subject'),
                validator: (v) => validateRequired(v, 'Subject'),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(c))],
                    onChanged: (v) => setState(() => _category = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _priority,
                    decoration: const InputDecoration(labelText: 'Priority'),
                    items: [for (final p in ['Low', 'Medium', 'High']) DropdownMenuItem(value: p, child: Text(p))],
                    onChanged: (v) => setState(() => _priority = v!),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: orders.any((o) => o.code == _order) ? _order : null,
                decoration: const InputDecoration(labelText: 'Related order (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None')),
                  for (final o in orders) DropdownMenuItem<String?>(value: o.code, child: Text('${o.code} · ${o.status.label}')),
                ],
                onChanged: (v) => setState(() => _order = v),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _message,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Describe your issue', alignLabelWithHint: true),
                validator: (v) => (v ?? '').trim().length < 10 ? 'Please add a few more details' : null,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => setState(() => _attachments++),
                icon: const Icon(Icons.attach_file),
                label: Text(_attachments == 0 ? 'Attach files' : '$_attachments file(s) attached'),
              ),
              const SizedBox(height: 24),
              AsyncButton(label: 'Submit ticket', icon: Icons.send, onPressed: _submit),
            ]),
          ),
        ),
      ),
    );
  }
}
