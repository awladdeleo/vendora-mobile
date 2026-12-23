import 'package:flutter_test/flutter_test.dart';
import 'package:vendora/widgets/article.dart';

void main() {
  test('reads headings, paragraphs, lists, links and pictures', () {
    final b = parseArticle(
      '<p>Hello <strong>big</strong> &amp; small</p>\n<h3 id="a">Title</h3>'
      '<ul>\n<li>One</li><li><p>Two</p></li></ul><ol><li>First</li></ol>'
      '<blockquote><p>Said</p></blockquote>'
      '<p>See <a href="https://x.test/a">this</a></p><img src="/media/a.jpg">',
    );
    expect(b.map((e) => e.kind), [
      ArticleKind.paragraph,
      ArticleKind.heading,
      ArticleKind.bullets,
      ArticleKind.numbers,
      ArticleKind.quote,
      ArticleKind.paragraph,
      ArticleKind.image,
    ]);
    expect(b[0].text, 'Hello big & small');
    expect(b[0].items.first[1].bold, isTrue);
    expect(b[2].items.length, 2);
    expect(b[5].items.first.last.link, 'https://x.test/a');
    expect(b[6].image, endsWith('/media/a.jpg'));
  });

  test('plain text and empty content', () {
    expect(parseArticle('Just text').single.text, 'Just text');
    expect(parseArticle('<p>&nbsp;</p>'), isEmpty);
  });
}
