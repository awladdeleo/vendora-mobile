import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/utils.dart';
import '../data/json.dart';
import 'common.dart';

enum ArticleKind { paragraph, heading, quote, bullets, numbers, image }

/// A run of text with one style.
class ArticleSpan {
  final String text;
  final bool bold;
  final bool italic;
  final String link;
  const ArticleSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.link = '',
  });
}

/// One piece of an article. A list keeps each of its points in [items];
/// the other kinds have a single item.
class ArticleBlock {
  final ArticleKind kind;
  final List<List<ArticleSpan>> items;
  final String image;
  const ArticleBlock(this.kind, {this.items = const [], this.image = ''});
  String get text => items.expand((i) => i).map((s) => s.text).join().trim();
}

final _token = RegExp(r'<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>|([^<]+|<)');
final _hidden = RegExp(
  r'<!--.*?-->|<(script|style)\b.*?</\1\s*>',
  caseSensitive: false,
  dotAll: true,
);

String _attr(String attrs, String name) {
  final m = RegExp(
    '\\b$name\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')',
    caseSensitive: false,
  ).firstMatch(attrs);
  return decodeEntities(m?.group(1) ?? m?.group(2) ?? '');
}

/// Reads the HTML the store's editor writes: headings, paragraphs, lists,
/// quotes, pictures, bold, italic and links. Other tags keep only their text.
List<ArticleBlock> parseArticle(String html) {
  final blocks = <ArticleBlock>[];
  var spans = <ArticleSpan>[];
  var kind = ArticleKind.paragraph;
  final lists = <ArticleKind>[];
  var inItem = false, newList = false;
  var bold = 0, italic = 0, quote = 0;
  var link = '';

  void flush() {
    final done = spans;
    spans = [];
    if (done.every((s) => s.text.trim().isEmpty)) return;
    final k = inItem && lists.isNotEmpty
        ? lists.last
        : quote > 0 && kind == ArticleKind.paragraph
        ? ArticleKind.quote
        : kind;
    final isList = k == ArticleKind.bullets || k == ArticleKind.numbers;
    if (isList && !newList && blocks.isNotEmpty && blocks.last.kind == k) {
      blocks.last.items.add(done);
    } else {
      blocks.add(ArticleBlock(k, items: [done]));
    }
    if (isList) newList = false;
  }

  for (final m in _token.allMatches(html.replaceAll(_hidden, ''))) {
    final text = m.group(4);
    if (text != null) {
      var t = decodeEntities(text).replaceAll(RegExp(r'\s+'), ' ');
      if (spans.isEmpty || spans.last.text.endsWith('\n')) t = t.trimLeft();
      if (t.isNotEmpty) {
        spans.add(
          ArticleSpan(t, bold: bold > 0, italic: italic > 0, link: link),
        );
      }
      continue;
    }
    final close = m.group(1) == '/';
    final step = close ? -1 : 1;
    switch (m.group(2)!.toLowerCase()) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        flush();
        kind = close ? ArticleKind.paragraph : ArticleKind.heading;
      case 'ul' || 'ol':
        flush();
        if (!close) {
          lists.add(
            m.group(2)!.toLowerCase() == 'ol'
                ? ArticleKind.numbers
                : ArticleKind.bullets,
          );
          newList = true;
        } else if (lists.isNotEmpty) {
          lists.removeLast();
        }
        inItem = false;
      case 'li':
        flush();
        inItem = !close;
      case 'blockquote':
        flush();
        quote = (quote + step).clamp(0, 9);
      case 'p' || 'div' || 'section' || 'tr' || 'figure' || 'figcaption':
        // a paragraph inside a list point belongs to that point
        if (!inItem) flush();
      case 'br':
        if (spans.isNotEmpty) spans.add(const ArticleSpan('\n'));
      case 'td' || 'th':
        if (close) spans.add(const ArticleSpan('  '));
      case 'b' || 'strong':
        bold = (bold + step).clamp(0, 9);
      case 'i' || 'em':
        italic = (italic + step).clamp(0, 9);
      case 'a':
        link = close ? '' : _attr(m.group(3)!, 'href');
      case 'img':
        final src = _attr(m.group(3)!, 'src');
        if (src.isNotEmpty) {
          flush();
          blocks.add(
            ArticleBlock(
              ArticleKind.image,
              image: Uri.parse(AppConfig.apiBaseUrl).resolve(src).toString(),
            ),
          );
        }
    }
  }
  flush();
  return blocks;
}

/// Draws the blocks of an article. [headingKeys] (one per heading, in order)
/// let a contents list scroll to a heading.
class ArticleView extends StatefulWidget {
  final List<ArticleBlock> blocks;
  final List<GlobalKey> headingKeys;
  const ArticleView(this.blocks, {super.key, this.headingKeys = const []});
  @override
  State<ArticleView> createState() => _ArticleViewState();
}

class _ArticleViewState extends State<ArticleView> {
  final _taps = <String, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _tap(String link) => _taps.putIfAbsent(
    link,
    () => TapGestureRecognizer()
      ..onTap = () {
        final uri = Uri.parse(AppConfig.apiBaseUrl).resolve(link);
        if (const {'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) {
          launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
  );

  Widget _text(List<ArticleSpan> spans, TextStyle style) => Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final s in spans)
          TextSpan(
            text: s.text,
            recognizer: s.link.isEmpty ? null : _tap(s.link),
            style: TextStyle(
              fontWeight: s.bold ? FontWeight.w800 : null,
              fontStyle: s.italic ? FontStyle.italic : null,
              color: s.link.isEmpty ? null : context.cs.primary,
              decoration: s.link.isEmpty ? null : TextDecoration.underline,
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    var heading = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in widget.blocks)
          KeyedSubtree(
            key:
                b.kind == ArticleKind.heading &&
                    heading < widget.headingKeys.length
                ? widget.headingKeys[heading++]
                : null,
            child: _block(b),
          ),
      ],
    );
  }

  Widget _block(ArticleBlock b) {
    final cs = context.cs;
    final body = TextStyle(
      fontSize: 16,
      height: 1.7,
      color: cs.onSurface.withValues(alpha: 0.86),
    );
    return switch (b.kind) {
      ArticleKind.heading => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: _text(
          b.items.first,
          TextStyle(
            fontSize: 19,
            height: 1.3,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
          ),
        ),
      ),
      ArticleKind.paragraph => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: _text(b.items.first, body),
      ),
      ArticleKind.quote => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.06),
          border: Border(left: BorderSide(color: cs.primary, width: 3)),
        ),
        child: _text(b.items.first, body.copyWith(fontStyle: FontStyle.italic)),
      ),
      ArticleKind.image => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: AppImage(b.image, radius: 4),
        ),
      ),
      ArticleKind.bullets || ArticleKind.numbers => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 2, bottom: 18),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(
          children: [
            for (final (i, item) in b.items.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(top: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: b.kind == ArticleKind.bullets
                          ? Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: cs.primary,
                            )
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _text(
                        item,
                        body.copyWith(fontSize: 15, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    };
  }
}
