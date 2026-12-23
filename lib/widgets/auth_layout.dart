import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils.dart';
import 'common.dart';

/// Sign-in and sign-up pages: a heading and the form on a card, scrolling
/// together. The header above already shows the logo.
class AuthLayout extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget footer;
  const AuthLayout({super.key, required this.icon, required this.title, required this.subtitle, required this.child, required this.footer});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(4)),
                  child: Icon(icon, color: AppColors.store.onHeader, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 12.5, height: 1.35, color: context.cs.onSurfaceVariant)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(4), boxShadow: softShadow(context)),
                child: child,
              ),
              const SizedBox(height: 14),
              footer,
            ],
          ),
        ),
      ),
    );
  }
}

/// Two choices with a line under the chosen one.
class AuthTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const AuthTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Container(
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: i == index ? context.cs.primary : context.cs.outline, width: i == index ? 2.5 : 1)),
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(fontWeight: i == index ? FontWeight.w800 : FontWeight.w500, color: i == index ? context.cs.primary : context.cs.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}
