import 'package:blog_admin/src/doc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解析 frontmatter 与正文', () {
    final parsed = splitFrontmatter('---\ntitle: Hello\nslug: hello-world\n---\n\nbody here');
    expect(parsed.meta['title'], 'Hello');
    expect(parsed.meta['slug'], 'hello-world');
    expect(parsed.body.trim(), 'body here');
  });

  test('无 frontmatter 时原样返回', () {
    final parsed = splitFrontmatter('just body');
    expect(parsed.meta, isEmpty);
    expect(parsed.body, 'just body');
  });

  test('frontmatter 往返不丢字段', () {
    final meta = <String, String>{
      'title': 'Test Post',
      'date': '2026-10-14',
      'tags': '["dart","flutter"]',
    };
    final text = buildFrontmatter(meta, 'hello world');
    final parsed = splitFrontmatter(text);
    expect(parsed.meta, meta);
    expect(parsed.body, 'hello world');
  });

  test('兼容 CRLF 换行', () {
    final parsed = splitFrontmatter('---\r\ntitle: A\r\n---\r\n\r\nbody');
    expect(parsed.meta['title'], 'A');
    expect(parsed.body, 'body');
  });

  test('tags 支持 JSON 数组与逗号分隔', () {
    expect(parseTags('["a","b"]'), ['a', 'b']);
    expect(parseTags('a, b , c'), ['a', 'b', 'c']);
    expect(parseTags(''), isEmpty);
  });

  test('slugify 保留中文并折叠空白', () {
    expect(slugify('Hello World'), 'hello-world');
    expect(slugify('  多  空格  '), '多-空格');
    expect(slugify('a/b:c'), 'abc');
  });

  test('applyMeta 回填并保留未知字段', () {
    final doc = PostDoc(
      dir: 'notes',
      fileSlug: 'x',
      meta: <String, String>{'cover': 'a.png', 'tags': '[]'},
      content: '',
    );
    doc.applyMeta(title: 'T', summary: 'S', date: '2026-01-01', tags: const ['k'], dir: 'notes');
    expect(doc.meta['cover'], 'a.png');
    expect(doc.meta['title'], 'T');
    expect(doc.meta['dir'], 'notes');
    expect(parseTags(doc.meta['tags']), ['k']);
  });
}
