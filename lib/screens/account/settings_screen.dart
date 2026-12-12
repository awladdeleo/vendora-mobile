import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/utils.dart';
import '../../state/settings_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(t.toUpperCase(), style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.8)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        header('Marketplace mode'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.storefront_outlined),
              title: const Text('Multi-vendor marketplace'),
              subtitle: Text(s.multiVendor
                  ? 'Stores, seller chat and per-store shipping are shown'
                  : 'Single store mode: one seller, one shipment'),
              value: s.multiVendor,
              onChanged: (v) {
                s.setMultiVendor(v);
                context.snack(v ? 'Switched to multi-vendor mode' : 'Switched to single-vendor mode');
              },
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text('Demo toggle. In production this comes from the backend "multivendor" setting.', style: context.tt.bodySmall),
        ),
        header('Appearance'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('System')),
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => s.setThemeMode(v.first),
            ),
          ),
        ),
        header('Region'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('Language'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(s.language.name), const Icon(Icons.chevron_right)]),
              onTap: () => _pick<AppLanguage>(
                context,
                'Language',
                AppLanguage.all,
                s.language,
                (l) => l.name,
                (l) {
                  s.setLanguage(l.code);
                  if (l.code != 'en') context.snack('Translations will load from the backend language files');
                },
              ),
            ),
            const Divider(indent: 56),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Currency'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text('${s.currency.code} (${s.currency.symbol})'), const Icon(Icons.chevron_right)]),
              onTap: () => _pick<Currency>(context, 'Currency', Currency.all, s.currency, (c) => '${c.code}  ${c.symbol}', s.setCurrency),
            ),
          ]),
        ),
        header('Notifications'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Push notifications'),
              subtitle: const Text('Order updates, price drops, flash sales'),
              value: s.pushNotifications,
              onChanged: s.setPush,
            ),
            const Divider(indent: 56),
            SwitchListTile(
              secondary: const Icon(Icons.mail_outline),
              title: const Text('Email updates'),
              subtitle: const Text('Newsletter and personalised offers'),
              value: s.emailNotifications,
              onChanged: s.setEmailNotifications,
            ),
          ]),
        ),
        header('Storage'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Clear search history'),
              onTap: () {
                s.clearRecentSearches();
                context.snack('Search history cleared');
              },
            ),
            const Divider(indent: 56),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const Text('Clear image cache'),
              onTap: () {
                PaintingBinding.instance.imageCache.clear();
                context.snack('Image cache cleared');
              },
            ),
          ]),
        ),
        const SizedBox(height: 24),
        Center(child: Text('${AppConfig.appName} · API ${AppConfig.apiBaseUrl}', style: context.tt.bodySmall)),
        const SizedBox(height: 24),
      ]),
    );
  }

  void _pick<T>(BuildContext context, String title, List<T> options, T selected, String Function(T) label, ValueChanged<T> onPick) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 8),
          for (final o in options)
            ListTile(
              title: Text(label(o)),
              trailing: o == selected ? Icon(Icons.check_circle, color: context.cs.primary) : null,
              onTap: () {
                Navigator.pop(ctx);
                onPick(o);
              },
            ),
        ]),
      ),
    );
  }
}
