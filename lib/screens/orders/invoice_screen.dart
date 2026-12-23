import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/downloads.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../state/settings_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';

/// The invoice on screen; "Download" saves the store's own PDF of it.
class InvoiceScreen extends StatefulWidget {
  final Order order;
  const InvoiceScreen({super.key, required this.order});
  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  bool _saving = false;
  Order get order => widget.order;

  Future<void> _download() async {
    setState(() => _saving = true);
    final name = 'invoice-${order.code.replaceAll('#', '')}.pdf';
    try {
      final pdf = await context.read<ShopRepository>().invoicePdf(order.code);
      final saved = await saveToDownloads(name, pdf);
      if (mounted) {
        context.snack(
          saved
              ? 'Saved to Downloads: $name'
              : 'Downloading is not available on this device',
          error: !saved,
        );
      }
    } on ApiException catch (e) {
      if (mounted) context.snack(e.message, error: true);
    } on PlatformException catch (e) {
      if (mounted) {
        context.snack(e.message ?? 'Could not save the file', error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _ink = Color(0xFF101828);
  static const _muted = Color(0xFF667085);
  static const _line = Color(0xFFEAECF0);

  static TextStyle _s([
    double size = 12,
    FontWeight w = FontWeight.w400,
    Color color = _ink,
  ]) => TextStyle(fontSize: size, fontWeight: w, color: color, height: 1.35);

  @override
  Widget build(BuildContext context) {
    final o = order;
    final c = context.read<CatalogProvider>().c;
    final on = AppColors.store.onHeader;
    final name = context.read<SettingsProvider>().storeName;
    final logo = context.read<CatalogProvider>().store.logo;

    return Scaffold(
      appBar: AppHeader(
        title: const Text('Invoice'),
        actions: [
          IconButton(
            tooltip: 'Download PDF',
            icon: _saving
                ? const ButtonSpinner()
                : const Icon(Icons.download_outlined),
            onPressed: _saving ? null : _download,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              // paper: white in dark mode too
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: softShadow(context),
                ),
                child: DefaultTextStyle(
                  style: _s(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          gradient: AppColors.headerGradient,
                        ),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            // the website's logo (drawn for this background); the name if there is none
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: logo.isEmpty
                                    ? _storeName(name, on)
                                    : Image.network(
                                        logo,
                                        height: 18,
                                        fit: BoxFit.contain,
                                        alignment: Alignment.centerLeft,
                                        errorBuilder: (_, _, _) =>
                                            _storeName(name, on),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              'INVOICE',
                              style: _s(
                                16,
                                FontWeight.w900,
                                on,
                              ).copyWith(letterSpacing: 2),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _pair('Invoice no.', o.code),
                            _pair('Date', fmtDate(o.date)),
                            _pair('Payment', o.payment.name),
                            _pair(
                              'Payment status',
                              o.paid ? 'Paid' : 'Unpaid',
                              color: o.paid
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            _pair('Order status', o.status.label),
                            const Divider(height: 22, color: _line),
                            Text(
                              'BILL TO',
                              style: _s(
                                10,
                                FontWeight.w800,
                                _muted,
                              ).copyWith(letterSpacing: 1),
                            ),
                            const SizedBox(height: 4),
                            if (o.address.name.isNotEmpty)
                              Text(
                                o.address.name,
                                style: _s(13, FontWeight.w700),
                              ),
                            Text(o.address.phone),
                            Text(o.address.full),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                      Container(
                        color: const Color(0xFFF2F4F7),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'ITEM',
                                style: _s(10, FontWeight.w800, _muted),
                              ),
                            ),
                            Text(
                              'AMOUNT',
                              style: _s(10, FontWeight.w800, _muted),
                            ),
                          ],
                        ),
                      ),
                      // the name gets the width; quantity and unit price sit under it
                      for (final it in o.items)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(bottom: BorderSide(color: _line)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.name,
                                      style: _s(12.5, FontWeight.w600),
                                    ),
                                    Text(
                                      '${it.qty} × ${context.money(it.price)}${it.cancelled ? ' · Cancelled' : ''}',
                                      style: _s(11.5, FontWeight.w400, _muted),
                                    ),
                                    if (context.multiVendor &&
                                        c.vendor(it.vendorId) != null)
                                      Text(
                                        'Sold by ${c.vendor(it.vendorId)!.name}',
                                        style: _s(11, FontWeight.w400, _muted),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                context.money(it.total),
                                style: _s(12.5, FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                        child: Column(
                          children: [
                            _pair('Subtotal', context.money(o.subtotal)),
                            _pair('Shipping', context.money(o.shipping)),
                            if (o.discount > 0)
                              _pair(
                                'Discount',
                                '-${context.money(o.discount)}',
                                color: AppColors.success,
                              ),
                            _pair('VAT', context.money(o.tax)),
                            if (o.cancelledTotal > 0)
                              _pair(
                                'Cancelled items',
                                '-${context.money(o.cancelledTotal)}',
                              ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4F7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Grand total',
                                style: _s(14, FontWeight.w800),
                              ),
                            ),
                            Text(
                              context.money(o.total),
                              style: _s(16, FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
                        child: Text(
                          'Thank you for shopping with $name!',
                          textAlign: TextAlign.center,
                          style: _s(12, FontWeight.w600, _muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }

  Widget _storeName(String name, Color color) => Text(
    name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _s(17, FontWeight.w900, color),
  );

  /// A label on the left, its value against the right edge.
  Widget _pair(String label, String value, {Color color = _ink}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _s(12, FontWeight.w400, _muted)),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: _s(12, FontWeight.w700, color),
          ),
        ),
      ],
    ),
  );
}
