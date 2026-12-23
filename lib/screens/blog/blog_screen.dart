import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../widgets/paged.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';
import '../../widgets/article.dart';

/// A small rounded label for a post's category.
class _CatPill extends StatelessWidget {
  final String text;
  final bool onImage;
  const _CatPill(this.text, {this.onImage = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: onImage
          ? Colors.white.withValues(alpha: 0.9)
          : context.cs.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: onImage ? Colors.black87 : context.cs.primary,
      ),
    ),
  );
}

/// Author, date and reading time on one quiet line.
class _Meta extends StatelessWidget {
  final BlogPost post;
  final Color? color;
  const _Meta(this.post, {this.color});
  @override
  Widget build(BuildContext context) {
    final c = color ?? context.cs.onSurfaceVariant;
    final st = TextStyle(fontSize: 11.5, color: c, fontWeight: FontWeight.w600);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Icon(Icons.calendar_today_rounded, size: 11, color: c),
        Text(fmtDate(post.date), style: st),
        Icon(Icons.circle, size: 3, color: c),
        Icon(Icons.schedule_rounded, size: 12, color: c),
        Text('${post.readMinutes} min', style: st),
      ],
    );
  }
}

class BlogCard extends StatelessWidget {
  final BlogPost post;
  const BlogCard(this.post, {super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: context.cs.surface,
    borderRadius: BorderRadius.circular(4),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(BlogDetailScreen(post: post)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: context.cs.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: AppImage(post.image, fit: BoxFit.cover),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${post.category.toUpperCase()} · ${post.readMinutes} MIN READ',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: context.cs.primary,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
    final list = _cat == null
        ? posts
        : posts.where((p) => p.category == _cat).toList();
    return Scaffold(
      appBar: AppHeader(title: const Text('Blog')),
      body: PullRefresh(
        onRefresh: () => context.read<CatalogProvider>().load(),
        child: Paged(
          key: ValueKey(_cat),
          total: list.length,
          size: 8,
          builder: (context, shown) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Chip(
                      'All',
                      _cat == null,
                      () => setState(() => _cat = null),
                    ),
                    for (final c in cats)
                      _Chip(c, _cat == c, () => setState(() => _cat = c)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (list.isNotEmpty) _Featured(list.first),
              for (final p in list.skip(1).take(shown - 1)) _PostRow(p),
              if (list.length > shown) const PageLoader(),
              const SizedBox(height: 8),
              const _Newsletter(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Chip(this.label, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: on ? AppColors.headerGradient : null,
          color: on ? null : context.cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: on ? null : Border.all(color: context.cs.outlineVariant),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: on ? AppColors.store.onHeader : context.cs.onSurface,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The newest post: a big picture with the title over it.
class _Featured extends StatelessWidget {
  final BlogPost post;
  const _Featured(this.post);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: () => context.push(BlogDetailScreen(post: post)),
        child: AspectRatio(
          aspectRatio: 1.25,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(post.image, fit: BoxFit.cover),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: _CatPill(post.category, onImage: true),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      post.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Meta(post, color: Colors.white70),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A compact row: picture on the left, category, title and details on the right.
class _PostRow extends StatelessWidget {
  final BlogPost post;
  const _PostRow(this.post);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: context.cs.surface,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(BlogDetailScreen(post: post)),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: context.cs.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 118,
                height: 118,
                child: AppImage(post.image, radius: 4, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 118,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CatPill(post.category),
                      const SizedBox(height: 6),
                      Text(
                        post.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          height: 1.28,
                        ),
                      ),
                      const Spacer(),
                      _Meta(post),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subscribe to our newsletter',
            style: context.tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Deals, new arrivals and stories — once a week.',
            style: context.tt.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'Your email',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: AsyncButton(
                  label: 'Subscribe',
                  onPressed: () async {
                    try {
                      await context.read<ShopRepository>().subscribeNewsletter(
                        _ctrl.text.trim(),
                      );
                      _ctrl.clear();
                      if (context.mounted) {
                        context.snack('Subscribed! Check your inbox.');
                      }
                    } catch (e) {
                      if (context.mounted) {
                        context.snack(e.toString(), error: true);
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class BlogDetailScreen extends StatefulWidget {
  final BlogPost post;
  const BlogDetailScreen({super.key, required this.post});
  @override
  State<BlogDetailScreen> createState() => _BlogDetailScreenState();
}

class _BlogDetailScreenState extends State<BlogDetailScreen> {
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);
  late Future<void> _loading;
  List<ArticleBlock> _blocks = const [];
  List<GlobalKey> _headingKeys = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final m = _scroll.position.maxScrollExtent;
      _progress.value = m <= 0 ? 0 : (_scroll.offset / m).clamp(0.0, 1.0);
    });
    _loading = _load();
  }

  // lists carry only the excerpt: the article is fetched on open
  Future<void> _load() async {
    final post = widget.post;
    final html = post.content.isNotEmpty
        ? post.content
        : await context.read<CatalogProvider>().blogContent(post);
    _blocks = parseArticle(html);
    _headingKeys = [
      for (final b in _blocks)
        if (b.kind == ArticleKind.heading) GlobalKey(),
    ];
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _jumpTo(int i) {
    final target = _headingKeys[i].currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      alignment: 0.03,
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final all = context.read<CatalogProvider>().c.blogs;
    // the same category first
    final others = [
      ...all.where((b) => b.id != post.id && b.category == post.category),
      ...all.where((b) => b.id != post.id && b.category != post.category),
    ];
    return Scaffold(
      appBar: const AppHeader(),
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scroll,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Hero(post),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (post.excerpt.isNotEmpty) ...[
                            Text(
                              post.excerpt,
                              style: TextStyle(
                                fontSize: 17.5,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                                color: context.cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          FutureBuilder<void>(
                            future: _loading,
                            builder: (_, snap) {
                              if (snap.hasError) return _failed();
                              if (snap.connectionState !=
                                  ConnectionState.done) {
                                return const SkeletonParagraph(lines: 8);
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_headingKeys.length > 2)
                                    _Contents([
                                      for (final b in _blocks)
                                        if (b.kind == ArticleKind.heading)
                                          b.text,
                                    ], onTap: _jumpTo),
                                  ArticleView(
                                    _blocks,
                                    headingKeys: _headingKeys,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    if (others.isNotEmpty) _more(others),
                  ],
                ),
              ),
            ),
          ),
          // how much has been read
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _progress,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 3,
                backgroundColor: Colors.transparent,
                color: context.cs.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _failed() => Row(
    children: [
      Expanded(
        child: Text(
          'Could not load the article.',
          style: context.tt.bodyMedium,
        ),
      ),
      TextButton(
        onPressed: () => setState(() => _loading = _load()),
        child: const Text('Try again'),
      ),
    ],
  );

  Widget _more(List<BlogPost> others) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.symmetric(vertical: 20),
    color: context.cs.primary.withValues(alpha: 0.06),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'More stories',
            style: context.tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: others.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) =>
                SizedBox(width: 240, child: BlogCard(others[i])),
          ),
        ),
      ],
    ),
  );
}

/// The picture with the category, title and date over it; the page's
/// background curves up over its bottom edge.
class _Hero extends StatelessWidget {
  final BlogPost post;
  const _Hero(this.post);
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 330),
    child: Stack(
      alignment: Alignment.bottomLeft,
      children: [
        Positioned.fill(child: AppImage(post.image, fit: BoxFit.cover)),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.15, 0.6, 1],
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.85),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 90, 20, 42),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CatPill(post.category, onImage: true),
              const SizedBox(height: 12),
              Text(
                post.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  height: 1.22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _Meta(post, color: Colors.white),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          child: Container(
            height: 23,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The article's headings; a tap scrolls to one.
class _Contents extends StatelessWidget {
  final List<String> headings;
  final ValueChanged<int> onTap;
  const _Contents(this.headings, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
              child: Text(
                'In this article',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
            for (final (i, h) in headings.indexed)
              InkWell(
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          h,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Icon(
                        Icons.arrow_downward_rounded,
                        size: 15,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
