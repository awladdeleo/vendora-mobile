import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/order_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/common.dart';
import '../../widgets/paged.dart';
import 'order_detail_screen.dart';
import 'refunds_screen.dart';

/// One return request: where it stands, what comes back (the product and,
/// when the store refunds it, the shipping), the request and its history.
class RefundDetailScreen extends StatefulWidget {
  /// The list's copy, shown at once; null when opened by its number.
  final RefundRequest? refund;
  final String id;

  /// A notification's text, when the number is not known: the return whose
  /// product it names is opened (the newest), else the returns list.
  final String about;
  RefundDetailScreen({super.key, required RefundRequest this.refund})
    : id = refund.id,
      about = '';

  /// From an order: only the number is known, the rest is fetched.
  const RefundDetailScreen.byId(this.id, {super.key})
    : refund = null,
      about = '';

  const RefundDetailScreen.about(this.about, {super.key})
    : refund = null,
      id = '';
  @override
  State<RefundDetailScreen> createState() => _RefundDetailScreenState();
}

class _RefundDetailScreenState extends State<RefundDetailScreen> {
  late RefundRequest? _r = widget.refund;
  bool _loading = true;
  bool _failed = false;
  bool _noDetails = false; // the details call failed: photos not loaded

  @override
  void initState() {
    super.initState();
    _load();
  }

  late String _id = widget.id;

  /// The newest return whose product the notification names; '' when none.
  Future<String> _match() async {
    final orders = context.read<OrderProvider>();
    if (orders.refunds.isEmpty) await orders.load(force: true);
    final text = widget.about.toLowerCase();
    return orders.refunds
            .where((r) {
              final name = r.item?.name.trim().toLowerCase() ?? '';
              return name.isNotEmpty && text.contains(name);
            })
            .firstOrNull
            ?.id ??
        '';
  }

  Future<void> _load() async {
    if (_id.isEmpty) {
      final found = await _match().catchError((_) => '');
      if (!mounted) return;
      if (found.isEmpty) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RefundsScreen()),
        );
        return;
      }
      setState(() => _id = found);
    }
    try {
      final fresh = await context.read<OrderProvider>().refund(_id);
      if (mounted) {
        setState(() {
          _r = fresh;
          _noDetails = false;
        });
      }
    } catch (_) {
      _noDetails = true;
      // the list's copy stays (no photos or history); or, opened by number,
      // the one in the returns list
      if (mounted && _r == null) {
        final orders = context.read<OrderProvider>();
        if (orders.refunds.isEmpty) await orders.load();
        _r = orders.refunds.where((x) => x.id == _id).firstOrNull;
        _failed = _r == null;
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static (IconData, String) _about(RefundStatus s) => switch (s) {
    RefundStatus.pending => (
      Icons.schedule,
      'Your request has been received and is under review.',
    ),
    RefundStatus.processing => (
      Icons.sync,
      'We are reviewing and processing your return.',
    ),
    RefundStatus.complete => (
      Icons.check_circle,
      'Your return has been approved and the refund completed.',
    ),
    RefundStatus.rejected => (
      Icons.cancel,
      'Your return request was not accepted.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final r = _r;
    const gap = SizedBox(height: 12);
    if (r == null) {
      return Scaffold(
        appBar: AppHeader(title: Text(_id.isEmpty ? 'Return' : 'Return #$_id')),
        body: _failed
            ? EmptyState(
                icon: Icons.assignment_return_outlined,
                title: 'Could not open this return',
                message: 'Check your connection and try again.',
                actionLabel: 'Try again',
                onAction: () {
                  setState(() => _failed = false);
                  _load();
                },
              )
            : const SkeletonDetail(),
      );
    }
    return Scaffold(
      appBar: AppHeader(title: Text('Return #${r.id}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _Banner(r, _about(r.status)),
            gap,
            if (r.item != null) ...[_Product(r), gap],
            _Money(r),
            gap,
            _Request(r, loading: _loading, failed: _noDetails),
            if (r.history.isNotEmpty) ...[gap, _History(r)],
            if (r.orderCode.isNotEmpty) ...[
              gap,
              OutlinedButton.icon(
                onPressed: () =>
                    context.push(OrderDetailScreen.byCode(r.orderCode)),
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text('View order ${r.orderCode}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final RefundRequest r;
  final (IconData, String) about;
  const _Banner(this.r, this.about);
  @override
  Widget build(BuildContext context) {
    final color = r.status.color;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(about.$1, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Return ${r.status.label.toLowerCase()}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(about.$2, style: context.tt.bodySmall),
                if (r.processedAt != null)
                  Text(
                    'Processed on ${fmtDateTime(r.processedAt!)}',
                    style: context.tt.bodySmall,
                  ),
                if (r.adminNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Store response',
                    style: context.tt.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(r.adminNote),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  final IconData icon;
  const _Title(this.text, this.icon);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, size: 18, color: context.cs.primary),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ],
    ),
  );
}

class _Product extends StatelessWidget {
  final RefundRequest r;
  const _Product(this.r);
  @override
  Widget build(BuildContext context) {
    final it = r.item!;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          AppImage(
            it.image,
            width: 56 * ImageShapes.product,
            height: 56,
            radius: 4,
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
                if (it.options.isNotEmpty)
                  Text(
                    it.options.values.join(', '),
                    style: context.tt.bodySmall,
                  ),
                const SizedBox(height: 2),
                Text(
                  '${context.money(it.price)} × ${it.qty}',
                  style: context.tt.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What comes back: the product part, the shipping (refunded or not) and the total.
class _Money extends StatelessWidget {
  final RefundRequest r;
  const _Money(this.r);
  @override
  Widget build(BuildContext context) {
    final decided = r.amountDecided;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Title('Refund', Icons.payments_outlined),
          InfoRow('Items returned', '${r.quantity}'),
          InfoRow('Product amount', context.money(r.itemAmount)),
          InfoRow(
            'Shipping charge',
            r.withShipping
                ? context.money(r.shipping)
                : decided
                ? 'Not refunded'
                : '—',
          ),
          if (r.paymentMethod.isNotEmpty) ...[
            InfoRow('Refunded by', r.paymentMethod),
          ],
          const Divider(height: 24),
          InfoRow(
            decided ? 'Total refund' : 'Estimated refund',
            context.money(r.amount),
            bold: true,
          ),
          if (!decided)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'The store sets the final amount when it decides on your request.',
                style: context.tt.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Request extends StatelessWidget {
  final RefundRequest r;
  final bool loading;
  final bool failed;
  const _Request(this.r, {required this.loading, this.failed = false});
  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Title('Your request', Icons.assignment_return_outlined),
        Text(r.reason, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (r.details.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(r.details, style: context.tt.bodySmall),
        ],
        const SizedBox(height: 4),
        Text('Sent on ${fmtDateTime(r.date)}', style: context.tt.bodySmall),
        const SizedBox(height: 12),
        Text(
          'Photos',
          style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (r.photos.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, url) in r.photos.indexed)
                InkWell(
                  onTap: () => _open(context, i),
                  child: AppImage(
                    url,
                    width: 72,
                    height: 72,
                    radius: 4,
                    fit: BoxFit.cover,
                  ),
                ),
            ],
          )
        else if (loading && r.photoCount > 0)
          const SizedBox(height: 72, child: PageLoader())
        else
          Text(
            r.photoCount > 0
                ? failed
                      ? "Couldn't load ${r.photoCount} photo(s). Pull down to try again."
                      : '${r.photoCount} photo(s) attached'
                : 'No photos attached.',
            style: context.tt.bodySmall,
          ),
      ],
    ),
  );

  void _open(BuildContext context, int first) => showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView(
            controller: PageController(initialPage: first),
            children: [
              for (final url in r.photos)
                InteractiveViewer(
                  child: AppImage(
                    url,
                    fit: BoxFit.contain,
                    background: Colors.black,
                  ),
                ),
            ],
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

class _History extends StatelessWidget {
  final RefundRequest r;
  const _History(this.r);

  static Color _color(String s) => switch (s.toLowerCase()) {
    'requested' => AppColors.info,
    _ => RefundStatus.fromLabel(s).color,
  };

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Title('History', Icons.history),
        for (final (i, h) in r.history.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: BoxDecoration(
                        color: _color(h.status),
                        shape: BoxShape.circle,
                      ),
                    ),
                    if (i < r.history.length - 1)
                      Expanded(
                        child: Container(width: 2, color: context.cs.outline),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < r.history.length - 1 ? 14 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          h.status,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(fmtDateTime(h.date), style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
