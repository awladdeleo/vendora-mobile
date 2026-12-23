import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/api_client.dart';
import '../../state/auth_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';
import 'order_detail_screen.dart';
import '../../widgets/app_header.dart';

/// Tracking by order number. A signed-in customer needs nothing more for their own
/// orders; a guest adds the email or phone the order was placed with.
class TrackOrderScreen extends StatefulWidget {
  const TrackOrderScreen({super.key});
  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _contact = TextEditingController();
  Order? _result;
  bool _tracking = false;
  bool _searched = false;

  /// Signed in, but looking for an order that was placed without signing in.
  bool _guestOrder = false;

  bool get _needsContact =>
      _guestOrder || !context.read<AuthProvider>().isLoggedIn;

  @override
  void dispose() {
    _code.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _track() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _tracking = true);
    try {
      final o = await context.read<OrderProvider>().track(
        _code.text,
        _needsContact ? _contact.text : null,
      );
      if (!mounted) return;
      setState(() {
        _result = o;
        _searched = true;
      });
    } on ApiException catch (e) {
      if (mounted) context.snack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _tracking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<AuthProvider>().isLoggedIn;
    final needsContact = _guestOrder || !signedIn;
    return Scaffold(
      appBar: AppHeader(title: const Text('Track order')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.local_shipping_outlined,
                              color: context.cs.primary,
                              size: 30,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Where is my order?',
                                style: context.tt.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          needsContact
                              ? 'Enter your order number and the email or phone used at checkout.'
                              : 'Enter your order number.',
                          style: context.tt.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _code,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Order number',
                            prefixIcon: Icon(Icons.tag),
                          ),
                          validator: (v) => validateRequired(v, 'Order number'),
                        ),
                        if (needsContact) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _contact,
                            decoration: const InputDecoration(
                              labelText: 'Email or phone',
                              prefixIcon: Icon(Icons.alternate_email),
                            ),
                            validator: (v) =>
                                validateRequired(v, 'Email or phone'),
                          ),
                        ],
                        const SizedBox(height: 16),
                        AsyncButton(
                          label: 'Track',
                          icon: Icons.search,
                          onPressed: _track,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // the order's card and timeline, as a skeleton while the search runs
              if (_tracking)
                const SizedBox(
                  height: 320,
                  child: SkeletonDetail(headerHeight: 60),
                )
              else if (_searched && _result == null)
                EmptyState(
                  icon: Icons.search_off,
                  title: 'Order not found',
                  message: needsContact
                      ? 'Check the order number and the email or phone, then try again.'
                      : 'No order with this number in your account.',
                  actionLabel: needsContact
                      ? null
                      : 'Ordered without signing in?',
                  onAction: needsContact
                      ? null
                      : () => setState(() {
                          _guestOrder = true;
                          _searched = false;
                        }),
                ),
              if (!_tracking && _result != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _result!.code,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            StatusChip(
                              _result!.status.label,
                              _result!.status.color,
                              icon: _result!.status.icon,
                            ),
                          ],
                        ),
                        if (_result!.trackingNumber != null)
                          Text(
                            'Courier tracking: ${_result!.trackingNumber}',
                            style: context.tt.bodySmall,
                          ),
                        const SizedBox(height: 16),
                        OrderTimeline(_result!),
                        OutlinedButton(
                          onPressed: () =>
                              context.push(OrderDetailScreen(order: _result!)),
                          child: const Text('View full details'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
