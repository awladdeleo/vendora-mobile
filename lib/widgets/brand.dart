import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/settings_provider.dart';

/// The app logo: the store's "Mobile app logo" (Settings > General on the website)
/// when one is set, otherwise the logo built into the app (assets/logo.png).
class VendoraMark extends StatelessWidget {
  final double size;
  final bool shadow;
  const VendoraMark({super.key, this.size = 44, this.shadow = true});

  static const asset = 'assets/logo.png';

  @override
  Widget build(BuildContext context) {
    final url = context.select<SettingsProvider, String>((s) => s.mobileLogo);
    final builtIn = Image.asset(asset, width: size, height: size, fit: BoxFit.contain);
    return Container(
      width: size,
      height: size,
      decoration: shadow
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.22),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: size * 0.3, offset: Offset(0, size * 0.1))],
            )
          : null,
      child: url.isEmpty
          ? builtIn
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.contain,
              // the built-in logo until the store's logo arrives, and if it can't load
              frameBuilder: (_, child, frame, sync) => frame == null && !sync ? builtIn : child,
              errorBuilder: (_, _, _) => builtIn,
            ),
    );
  }
}

/// The logo for headers; the store name beside it only where asked (the invoice).
class VendoraLogo extends StatelessWidget {
  final double size;
  final Color? textColor;
  final bool showName;
  const VendoraLogo({super.key, this.size = 36, this.textColor, this.showName = false});
  @override
  Widget build(BuildContext context) {
    final name = context.select<SettingsProvider, String>((s) => s.storeName);
    if (!showName) return VendoraMark(size: size, shadow: false);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      VendoraMark(size: size, shadow: false),
      SizedBox(width: size * 0.28),
      // no Flexible: the invoice puts this in a FittedBox, which gives unbounded width
      Text(
        name,
        maxLines: 1,
        style: TextStyle(fontSize: size * 0.62, fontWeight: FontWeight.w900, letterSpacing: -0.6, color: textColor ?? Theme.of(context).colorScheme.onSurface),
      ),
    ]);
  }
}
