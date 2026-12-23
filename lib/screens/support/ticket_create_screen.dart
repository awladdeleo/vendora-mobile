import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'ticket_detail_screen.dart';
import '../../widgets/app_header.dart';

class TicketCreateScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialCategory;
  final String? orderCode;
  const TicketCreateScreen({
    super.key,
    this.initialSubject,
    this.initialCategory,
    this.orderCode,
  });
  @override
  State<TicketCreateScreen> createState() => _TicketCreateScreenState();
}

class _TicketCreateScreenState extends State<TicketCreateScreen> {
  final _form = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.initialSubject);
  final _message = TextEditingController();
  // key -> label, from the store (GET /config: support.categories / priorities)
  late final Map<String, String> _categories =
      _options(context.read<CatalogProvider>().store.ticketCategories, const {
        'order': 'Order Issue',
        'payment': 'Payment Problem',
        'product': 'Product Inquiry',
        'shipping': 'Shipping & Delivery',
        'refund': 'Refund Request',
        'account': 'Account & Profile',
        'other': 'Other',
      });
  late final Map<String, String> _priorities = _options(
    context.read<CatalogProvider>().store.ticketPriorities,
    const {
      'low': 'Low',
      'medium': 'Medium',
      'high': 'High',
      'urgent': 'Urgent',
    },
  );
  late String _category = _pick(_categories, widget.initialCategory);
  late String _priority = _pick(_priorities, 'medium');
  late String? _order = widget.orderCode;

  static Map<String, String> _options(
    Map<String, String> fromStore,
    Map<String, String> fallback,
  ) => fromStore.isEmpty ? fallback : fromStore;

  /// Matches a key or a label ("Payment" -> payment); else the first option.
  static String _pick(Map<String, String> options, String? wanted) {
    final w = (wanted ?? '').toLowerCase();
    for (final e in options.entries) {
      if (e.key == w || e.value.toLowerCase().startsWith(w) && w.isNotEmpty) {
        return e.key;
      }
    }
    return options.keys.first;
  }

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
    );
    if (!mounted) return;
    context.snack(
      'Ticket ${t.number.isEmpty ? t.id : t.number} created. We usually reply within a few hours.',
    );
    context.pushReplacement(TicketDetailScreen(ticket: t));
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>().orders;
    return Scaffold(
      appBar: AppHeader(title: const Text('New support ticket')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFormField(
                  controller: _subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  validator: (v) => validateRequired(v, 'Subject'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          for (final c in _categories.entries)
                            DropdownMenuItem(
                              value: c.key,
                              child: Text(
                                c.value,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _category = v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _priority,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: [
                          for (final p in _priorities.entries)
                            DropdownMenuItem(
                              value: p.key,
                              child: Text(p.value),
                            ),
                        ],
                        onChanged: (v) => setState(() => _priority = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: orders.any((o) => o.code == _order)
                      ? _order
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Related order (optional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None'),
                    ),
                    for (final o in orders)
                      DropdownMenuItem<String?>(
                        value: o.code,
                        child: Text('${o.code} · ${o.status.label}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _order = v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _message,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Describe your issue',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) => (v ?? '').trim().length < 10
                      ? 'Please add a few more details'
                      : null,
                ),
                const SizedBox(height: 24),
                AsyncButton(
                  label: 'Submit ticket',
                  icon: Icons.send,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
