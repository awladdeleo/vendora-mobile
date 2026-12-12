import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/catalog_provider.dart';
import '../../state/settings_provider.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';
import '../shop/product_list_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit(String q) {
    if (q.trim().isEmpty) return;
    context.read<SettingsProvider>().addRecentSearch(q);
    context.push(ProductListScreen(query: ProductQuery(title: '"${q.trim()}"', text: q.trim())));
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final settings = context.watch<SettingsProvider>();
    final q = _ctrl.text;
    final suggestions = cat.suggestions(q);
    final instant = q.trim().length >= 2 ? cat.base(ProductQuery(title: '', text: q)).take(4).toList() : const [];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: _submit,
            decoration: InputDecoration(
              hintText: 'Search products, brands, stores',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: q.isEmpty
                  ? IconButton(icon: const Icon(Icons.mic_none), onPressed: () => context.snack('Voice search coming soon'))
                  : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_ctrl.clear)),
            ),
          ),
        ),
      ),
      body: q.trim().isEmpty
          ? ListView(padding: const EdgeInsets.all(16), children: [
              if (settings.recentSearches.isNotEmpty) ...[
                Row(children: [
                  Text('Recent searches', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  TextButton(onPressed: settings.clearRecentSearches, child: const Text('Clear')),
                ]),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in settings.recentSearches)
                    InputChip(
                      avatar: const Icon(Icons.history, size: 16),
                      label: Text(s),
                      onPressed: () {
                        _ctrl.text = s;
                        _submit(s);
                      },
                      onDeleted: () => settings.removeRecentSearch(s),
                    ),
                ]),
                const SizedBox(height: 24),
              ],
              Text('Popular searches', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, s) in cat.c.popularSearches.indexed)
                  ActionChip(
                    avatar: Icon(i < 3 ? Icons.local_fire_department : Icons.trending_up, size: 16, color: i < 3 ? Colors.deepOrange : null),
                    label: Text(s),
                    onPressed: () {
                      _ctrl.text = s;
                      _submit(s);
                    },
                  ),
              ]),
              const SizedBox(height: 24),
              Text('Browse categories', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              for (final c in cat.c.categories)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: c.color.withValues(alpha: 0.12), child: Icon(c.icon, color: c.color, size: 20)),
                  title: Text(c.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(ProductListScreen(query: ProductQuery(title: c.name, categoryId: c.id))),
                ),
            ])
          : ListView(children: [
              for (final s in suggestions)
                ListTile(
                  leading: const Icon(Icons.search, size: 20),
                  title: _Highlighted(text: s, query: q),
                  trailing: IconButton(
                    icon: const Icon(Icons.north_west, size: 18),
                    onPressed: () => setState(() {
                      _ctrl.text = s;
                      _ctrl.selection = TextSelection.collapsed(offset: s.length);
                    }),
                  ),
                  onTap: () => _submit(s),
                ),
              if (instant.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('Products', style: TextStyle(fontWeight: FontWeight.w800))),
                for (final p in instant)
                  ListTile(
                    leading: AppImage(p.thumbnail, width: 48, height: 48, radius: 10, fit: BoxFit.contain),
                    title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(context.money(p.salePrice), style: TextStyle(color: context.cs.primary, fontWeight: FontWeight.w700)),
                    onTap: () => context.push(ProductDetailScreen(product: p)),
                  ),
              ],
              if (suggestions.isEmpty && instant.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: EmptyState(icon: Icons.search_off, title: 'No matches', message: 'Try a different keyword or check the spelling.'),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton.icon(
                  onPressed: () => _submit(q),
                  icon: const Icon(Icons.search),
                  label: Text('See all results for "$q"'),
                ),
              ),
            ]),
    );
  }
}

class _Highlighted extends StatelessWidget {
  final String text;
  final String query;
  const _Highlighted({required this.text, required this.query});
  @override
  Widget build(BuildContext context) {
    final i = text.toLowerCase().indexOf(query.trim().toLowerCase());
    if (i < 0) return Text(text);
    final end = i + query.trim().length;
    return Text.rich(TextSpan(children: [
      TextSpan(text: text.substring(0, i)),
      TextSpan(text: text.substring(i, end), style: TextStyle(fontWeight: FontWeight.w800, color: context.cs.primary)),
      TextSpan(text: text.substring(end)),
    ]), maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}
