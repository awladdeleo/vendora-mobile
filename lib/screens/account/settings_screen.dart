import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../state/settings_provider.dart';
import '../../widgets/app_header.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    Widget header(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(
        t.toUpperCase(),
        style: context.tt.bodySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
    return Scaffold(
      appBar: AppHeader(title: const Text('Settings')),
      body: ListView(
        children: [
          header('Appearance'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined),
                    label: Text('System'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Dark'),
                  ),
                ],
                selected: {s.themeMode},
                onSelectionChanged: (v) => s.setThemeMode(v.first),
              ),
            ),
          ),
          header('Theme colour'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Wrap(
                alignment: WrapAlignment.start,
                runSpacing: 12,
                children: [
                  _Swatch(
                    name: 'Default',
                    theme: s.storeColors,
                    selected: ThemePreset.find(s.themePreset) == null,
                    onTap: () => _setColours(s, ''),
                  ),
                  for (final p in ThemePreset.all)
                    _Swatch(
                      name: p.name,
                      theme: p.theme,
                      selected: s.themePreset == p.id,
                      onTap: () => _setColours(s, p.id),
                    ),
                ],
              ),
            ),
          ),
          header('Region'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.language),
                  title: const Text('Language'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.language.name),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _pick<AppLanguage>(
                    context,
                    'Language',
                    AppLanguage.all,
                    s.language,
                    (l) => l.name,
                    (l) {
                      s.setLanguage(l.code);
                      if (l.code != 'en') {
                        context.snack(
                          'Translations will load from the backend language files',
                        );
                      }
                    },
                  ),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: const Text('Currency'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${s.currency.code} (${s.currency.symbol})'),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _pick<Currency>(
                    context,
                    'Currency',
                    Currency.all,
                    s.currency,
                    (c) => '${c.code}  ${c.symbol}',
                    s.setCurrency,
                  ),
                ),
              ],
            ),
          ),
          header('Notifications'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Push notifications'),
                  subtitle: const Text(
                    'Order updates, price drops, flash sales',
                  ),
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
              ],
            ),
          ),
          header('Storage'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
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
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '${AppConfig.appName} · API ${AppConfig.apiBaseUrl}',
              style: context.tt.bodySmall,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _setColours(SettingsProvider s, String id) {
    s.setThemePreset(id);
    // widgets that read the colours directly don't follow the theme: redraw them all
    void redraw(Element e) {
      e.markNeedsBuild();
      e.visitChildren(redraw);
    }

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => WidgetsBinding.instance.rootElement?.visitChildren(redraw),
    );
  }

  void _pick<T>(
    BuildContext context,
    String title,
    List<T> options,
    T selected,
    String Function(T) label,
    ValueChanged<T> onPick,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const SizedBox(height: 8),
            for (final o in options)
              ListTile(
                title: Text(label(o)),
                trailing: o == selected
                    ? Icon(Icons.check_circle, color: context.cs.primary)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  onPick(o);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final String name;
  final StoreTheme theme;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({
    required this.name,
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 76,
    child: InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                width: 2,
                color: selected ? context.cs.primary : Colors.transparent,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: LinearGradient(
                  colors: theme.header.length == 1
                      ? [theme.header.first, theme.header.first]
                      : theme.header,
                ),
              ),
              child: selected
                  ? Icon(Icons.check, color: theme.onHeader, size: 22)
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}
