import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';

class BlogCard extends StatelessWidget {
  final BlogPost post;
  const BlogCard(this.post, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(BlogDetailScreen(post: post)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(aspectRatio: 16 / 9, child: AppImage(post.image, fit: BoxFit.cover)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${post.category.toUpperCase()} · ${post.readMinutes} MIN READ',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: context.cs.primary, letterSpacing: 0.5)),
                const SizedBox(height: 4),
                Text(post.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
              ]),
            ),
          ]),
        ),
      );
}

class BlogScreen extends StatefulWidget {
  const BlogScreen({super.key});
  @override
  State<BlogScreen> createState() => _BlogScreenState();
}

class _BlogScreenState extends State<BlogScreen> {
  String? _cat;
  @override
  Widget build(BuildContext context) {
    final posts = context.watch<CatalogProvider>().c.blogs;
    final cats = posts.map((p) => p.category).toSet().toList();
    final list = _cat == null ? posts : posts.where((p) => p.category == _cat).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Blog')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('All'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null)),
          for (final c in cats) ChoiceChip(label: Text(c), selected: _cat == c, onSelected: (_) => setState(() => _cat = c)),
        ]),
        const SizedBox(height: 14),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(BlogDetailScreen(post: p)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(aspectRatio: 2, child: AppImage(p.image)),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.category.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.cs.primary)),
                      const SizedBox(height: 4),
                      Text(p.title, style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(p.excerpt, style: context.tt.bodySmall?.copyWith(fontSize: 13, height: 1.4)),
                      const SizedBox(height: 10),
                      Text('${p.author} · ${fmtDate(p.date)} · ${p.readMinutes} min read', style: context.tt.bodySmall),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 8),
        const _Newsletter(),
      ]),
    );
  }
}

class _Newsletter extends StatefulWidget {
  const _Newsletter();
  @override
  State<_Newsletter> createState() => _NewsletterState();
}

class _NewsletterState extends State<_Newsletter> {
  final _ctrl = TextEditingController();
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Subscribe to our newsletter', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Deals, new arrivals and stories — once a week.', style: context.tt.bodySmall),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _ctrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Your email', isDense: true))),
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: AsyncButton(
                  label: 'Subscribe',
                  onPressed: () async {
                    try {
                      await context.read<ShopRepository>().subscribeNewsletter(_ctrl.text.trim());
                      _ctrl.clear();
                      if (context.mounted) context.snack('Subscribed! Check your inbox.');
                    } catch (e) {
                      if (context.mounted) context.snack(e.toString(), error: true);
                    }
                  },
                ),
              ),
            ]),
          ]),
        ),
      );
}

class BlogDetailScreen extends StatelessWidget {
  final BlogPost post;
  const BlogDetailScreen({super.key, required this.post});
  @override
  Widget build(BuildContext context) {
    final others = context.read<CatalogProvider>().c.blogs.where((b) => b.id != post.id).toList();
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 260,
          flexibleSpace: FlexibleSpaceBar(background: AppImage(post.image)),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  StatusChip(post.category, context.cs.primary),
                  const SizedBox(height: 10),
                  Text(post.title, style: context.tt.headlineSmall),
                  const SizedBox(height: 10),
                  Row(children: [
                    CircleAvatar(radius: 16, child: Text(post.author.isEmpty ? '?' : post.author[0])),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${post.author} · ${fmtDate(post.date)} · ${post.readMinutes} min read', style: context.tt.bodySmall)),
                  ]),
                  const Divider(height: 32),
                  Text(post.excerpt, style: context.tt.titleMedium?.copyWith(height: 1.5)),
                  const SizedBox(height: 16),
                  // lists carry only the excerpt: the article is fetched on open
                  FutureBuilder<String>(
                    future: post.content.isNotEmpty ? Future.value(post.content) : context.read<CatalogProvider>().blogContent(post),
                    builder: (_, snap) => snap.hasData
                        ? Text(snap.data!, style: context.tt.bodyLarge?.copyWith(height: 1.7))
                        : snap.hasError
                            ? Text('Could not load the article.', style: context.tt.bodySmall)
                            : const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  ),
                  const SizedBox(height: 28),
                  Text('More stories', style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 236,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: others.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => SizedBox(width: 240, child: BlogCard(others[i])),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
