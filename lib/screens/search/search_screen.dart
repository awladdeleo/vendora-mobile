import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../state/settings_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/paged.dart';
import '../main_shell.dart';
import '../product/product_detail_screen.dart';
import '../shop/product_list_screen.dart';
import '../../widgets/app_header.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();

  /// The first few matches, asked of the server once typing pauses.
  List<Product> _instant = const [];
  String _asked = '';
  bool _searching = false;
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_changed);
  }

  void _changed() {
    final q = _ctrl.text.trim();
    if (q == _asked) return;
    _asked = q;
    _typing?.cancel();
    if (q.length < 2) {
      setState(() {
        _instant = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _typing = Timer(const Duration(milliseconds: 350), () async {
      var found = const <Product>[];
      try {
        final cat = context.read<CatalogProvider>();
        found = (await cat.listing(
          ProductQuery(title: '', text: q),
          const ProductFilter(),
          SortOption.relevance,
          perPage: 4,
        )).items;
      } on ApiException {
        // no preview; "See all results" still works
      }
      if (!mounted || q != _asked) return;
      setState(() {
        _instant = found;
        _searching = false;
      });
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _submit(String q) {
    if (q.trim().isEmpty) return;
    context.read<SettingsProvider>().addRecentSearch(q);
    context.push(
      ProductListScreen(
        query: ProductQuery(title: '"${q.trim()}"', text: q.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final settings = context.watch<SettingsProvider>();
    final q = _ctrl.text;
    final instant = q.trim().length >= 2 ? _instant : const <Product>[];
    // categories and brands; the products found are listed under them
    final suggestions = cat.suggestions(q);

    return Scaffold(
      appBar: AppHeader(
        search: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: _submit,
          decoration: InputDecoration(
            hintText: 'Search products, brands, stores',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            contentPadding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(height: 38),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 38,
            ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 38,
            ),
            suffixIcon: q.isEmpty
                ? IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: const Icon(Icons.mic_none),
                    onPressed: () => context.snack('Voice search coming soon'),
                  )
                : IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_ctrl.clear),
                  ),
          ),
        ),
      ),
      body: q.trim().isEmpty
          ? ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (settings.recentSearches.isNotEmpty) ...[
                  _Label(
                    Icons.history_rounded,
                    'Recent searches',
                    trailing: TextButton(
                      onPressed: settings.clearRecentSearches,
                      child: const Text('Clear'),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in settings.recentSearches)
                        _Term(
                          s,
                          icon: Icons.history_rounded,
                          onTap: () {
                            _ctrl.text = s;
                            _submit(s);
                          },
                          onRemove: () => settings.removeRecentSearch(s),
                        ),
                    ],
                  ),
                ],
                if (cat.c.popularSearches.isNotEmpty) ...[
                  const _Label(
                    Icons.local_fire_department_rounded,
                    'Trending now',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, s) in cat.c.popularSearches.indexed)
                        _Term(
                          s,
                          icon: i < 3
                              ? Icons.local_fire_department_rounded
                              : Icons.trending_up_rounded,
                          iconColor: i < 3 ? AppColors.sale : null,
                          onTap: () {
                            _ctrl.text = s;
                            _submit(s);
                          },
                        ),
                    ],
                  ),
                ],
                if (cat.c.categories.isNotEmpty) ...[
                  _Label(
                    Icons.grid_view_rounded,
                    'Browse categories',
                    trailing: TextButton(
                      onPressed: () =>
                          MainShell.current?.goTo(ShellTab.categories),
                      child: const Text('See all'),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, box) {
                      const gap = 10.0;
                      final cols = box.maxWidth >= 560 ? 5 : 3;
                      final w = (box.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          // the first twelve; the rest are under "See all"
                          for (final c in cat.c.categories.take(12))
                            SizedBox(
                              width: w,
                              child: Material(
                                color: context.cs.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                  side: BorderSide(color: context.cs.outline),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => context.push(
                                    ProductListScreen(
                                      query: ProductQuery(
                                        title: c.name,
                                        categoryId: c.id,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      6,
                                      12,
                                      6,
                                      10,
                                    ),
                                    child: Column(
                                      children: [
                                        CategoryImage(c, size: 46),
                                        const SizedBox(height: 8),
                                        // two lines tall, so every tile is the same height
                                        SizedBox(
                                          height: 28,
                                          child: Center(
                                            child: Text(
                                              c.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                height: 1.2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (suggestions.isNotEmpty) ...[
                  const _Label(Icons.search_rounded, 'Suggestions'),
                  _Group(
                    children: [
                      for (final s in suggestions)
                        InkWell(
                          onTap: () => _submit(s),
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                  color: context.cs.onSurfaceVariant,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _Highlighted(text: s, query: q),
                                ),
                                // puts the suggestion in the box, to refine it
                                InkWell(
                                  onTap: () => setState(() {
                                    _ctrl.text = s;
                                    _ctrl.selection = TextSelection.collapsed(
                                      offset: s.length,
                                    );
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.all(13),
                                    child: Icon(
                                      Icons.north_west_rounded,
                                      size: 18,
                                      color: context.cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (instant.isNotEmpty) ...[
                  const _Label(Icons.shopping_bag_outlined, 'Products'),
                  _Group(
                    children: [
                      for (final p in instant)
                        InkWell(
                          onTap: () =>
                              context.push(ProductDetailScreen(product: p)),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                AppImage(
                                  p.thumbnail,
                                  width: 56 * ImageShapes.product,
                                  height: 56,
                                  radius: 4,
                                  fit: BoxFit.cover,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _Highlighted(text: p.name, query: q),
                                      const SizedBox(height: 3),
                                      RatingInline(
                                        p.rating,
                                        count: p.reviewCount,
                                        size: 11,
                                      ),
                                      const SizedBox(height: 3),
                                      PriceRow(
                                        price: p.salePrice,
                                        original: p.hasDiscount
                                            ? p.price
                                            : null,
                                        fontSize: 14,
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: context.cs.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: PageLoader(),
                  ),
                if (suggestions.isEmpty && instant.isEmpty && !_searching)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No matches',
                      message: 'Try a different keyword or check the spelling.',
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _submit(q),
                  icon: const Icon(Icons.search_rounded),
                  label: Text(
                    'See all results for "${q.trim()}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
    );
  }
}

/// A small heading with an icon: "Recent searches", "Products"…
class _Label extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? trailing;
  const _Label(this.icon, this.text, {this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: trailing == null ? 18 : 10,
      bottom: trailing == null ? 10 : 4,
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: context.cs.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A search term as a chip (optionally with a remove cross).
class _Term extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? iconColor;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  const _Term(
    this.text, {
    required this.icon,
    this.iconColor,
    required this.onTap,
    this.onRemove,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: context.cs.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: BorderSide(color: context.cs.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 8, onRemove == null ? 12 : 6, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: iconColor ?? context.cs.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onRemove != null)
              InkWell(
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: context.cs.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Rows on one card, with a thin line between them.
class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});
  @override
  Widget build(BuildContext context) => Material(
    color: context.cs.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: BorderSide(color: context.cs.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) Divider(height: 1, color: context.cs.outline),
          c,
        ],
      ],
    ),
  );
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
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, i)),
          TextSpan(
            text: text.substring(i, end),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: context.cs.primary,
            ),
          ),
          TextSpan(text: text.substring(end)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
