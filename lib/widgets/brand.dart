import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';

class VendoraMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const VendoraMark({super.key, this.size = 44, this.onDark = false});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: onDark ? null : AppColors.brandGradient,
          color: onDark ? Colors.white : null,
          borderRadius: BorderRadius.circular(2),
          boxShadow: [
            BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: size * 0.4, offset: Offset(0, size * 0.12)),
          ],
        ),
        child: Icon(Icons.storefront_rounded, size: size * 0.56, color: onDark ? AppColors.primary : Colors.white),
      );
}

class VendoraLogo extends StatelessWidget {
  final double size;
  final Color? textColor;
  const VendoraLogo({super.key, this.size = 36, this.textColor});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        VendoraMark(size: size),
        SizedBox(width: size * 0.28),
        Text(
          AppConfig.appName,
          style: TextStyle(fontSize: size * 0.62, fontWeight: FontWeight.w900, letterSpacing: -0.6, color: textColor ?? Theme.of(context).colorScheme.onSurface),
        ),
      ]);
}
