import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/brand.dart';

/// Printable invoice view. Hook "Download" to the backend
/// `user/invoice-download/{key}` route for a real PDF.
class InvoiceScreen extends StatelessWidget {
  final Order order;
  const InvoiceScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final o = order;
    final c = context.read<CatalogProvider>().c;
    const ink = Color(0xFF101828);
    const muted = Color(0xFF667085);
    TextStyle s([double size = 12, FontWeight w = FontWeight.w400, Color color = ink]) => TextStyle(fontSize: size, fontWeight: w, color: color);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice'),
        actions: [
          IconButton(
            tooltip: 'Download PDF',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => context.snack('Invoice download will use the backend PDF endpoint'),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20)],
              ),
              child: DefaultTextStyle(
                style: s(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Flexible(
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: VendoraLogo(size: 30, textColor: ink)),
                    ),
                    const SizedBox(width: 12),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('INVOICE', style: s(20, FontWeight.w900)),
                      Text(o.code, style: s(12, FontWeight.w600, muted)),
                      Text(fmtDate(o.date), style: s(12, FontWeight.w400, muted)),
                    ]),
                  ]),
                  const SizedBox(height: 24),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('BILL TO', style: s(10, FontWeight.w800, muted)),
                        const SizedBox(height: 4),
                        Text(o.address.name, style: s(13, FontWeight.w700)),
                        Text(o.address.phone),
                        Text(o.address.full),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('PAYMENT', style: s(10, FontWeight.w800, muted)),
                        const SizedBox(height: 4),
                        Text(o.payment.name, style: s(13, FontWeight.w700)),
                        Text(o.paid ? 'Paid' : 'Unpaid'),
                        Text('Status: ${o.status.label}'),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 22),
                  Container(
                    color: const Color(0xFFF2F4F7),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(children: [
                      Expanded(flex: 5, child: Text('ITEM', style: s(10, FontWeight.w800, muted))),
                      Expanded(child: Text('QTY', textAlign: TextAlign.center, style: s(10, FontWeight.w800, muted))),
                      Expanded(flex: 2, child: Text('PRICE', textAlign: TextAlign.end, style: s(10, FontWeight.w800, muted))),
                      Expanded(flex: 2, child: Text('TOTAL', textAlign: TextAlign.end, style: s(10, FontWeight.w800, muted))),
                    ]),
                  ),
                  for (final it in o.items)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEAECF0)))),
                      child: Row(children: [
                        Expanded(
                          flex: 5,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(it.name, style: s(12, FontWeight.w600)),
                            if (context.multiVendor) Text('Sold by ${c.vendor(it.vendorId)?.name ?? ''}', style: s(10, FontWeight.w400, muted)),
                          ]),
                        ),
                        Expanded(child: Text('${it.qty}', textAlign: TextAlign.center)),
                        Expanded(flex: 2, child: Text(context.money(it.price), textAlign: TextAlign.end)),
                        Expanded(flex: 2, child: Text(context.money(it.total), textAlign: TextAlign.end, style: s(12, FontWeight.w700))),
                      ]),
                    ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 260,
                      child: Column(children: [
                        _row('Subtotal', context.money(o.subtotal), s()),
                        _row('Shipping', context.money(o.shipping), s()),
                        if (o.discount > 0) _row('Discount', '-${context.money(o.discount)}', s()),
                        _row('VAT', context.money(o.tax), s()),
                        const Divider(color: Color(0xFFEAECF0)),
                        _row('Grand total', context.money(o.total), s(15, FontWeight.w900)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Center(child: Text('Thank you for shopping with ${AppConfig.appName}!', style: s(12, FontWeight.w600, muted))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String a, String b, TextStyle st) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Expanded(child: Text(a, style: st)), Text(b, style: st)]),
      );
}
