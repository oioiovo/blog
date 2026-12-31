import 'dart:io';

import 'package:blog_admin/src/app_shell.dart';
import 'package:blog_admin/src/repo.dart';
import 'package:blog_admin/src/ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('blog_admin_test');
    Directory(p.join(tmp.path, 'content', 'posts', 'notes')).createSync(recursive: true);
    Directory(p.join(tmp.path, 'config')).createSync(recursive: true);
    File(p.join(tmp.path, 'content', 'README.md')).writeAsStringSync('# 关于\n\n你好');
    File(p.join(tmp.path, 'content', 'posts', 'notes', 'hello.md')).writeAsStringSync(
      '---\ntitle: Hello World\ndate: 2026-01-02\ndir: android/framework\ntags: ["a"]\n---\n\n## 小标题\n\n正文内容',
    );
    File(p.join(tmp.path, 'config', 'site.json'))
        .writeAsStringSync('{"name":"谌","url":"https://example.com"}');
    File(p.join(tmp.path, 'config', 'projects.json'))
        .writeAsStringSync('[{"href":"https://github.com/a/b","showStars":true}]');
    File(p.join(tmp.path, 'config', 'about.json')).writeAsStringSync(
      '{"intro":["hi"],"stack":[{"group":"语言","items":"Dart"}],'
      '"experience":[{"period":"2022-07 — 至今","role":"工程师","org":"某公司"}]}',
    );
  });

  tearDown(() {
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows 上偶发句柄占用，临时目录交给系统清理
    }
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: AppShell(repo: BlogRepo(tmp.path))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('打开文章、渲染预览并保存', (tester) async {
    await pumpApp(tester);

    expect(find.textContaining('select a post to edit', findRichText: true), findsOneWidget);
    expect(find.text('hello.md'), findsOneWidget);

    await tester.tap(find.text('hello.md'));
    await tester.pumpAndSettle();

    expect(find.text('保存'), findsOneWidget);
    expect(find.byType(MarkdownBody), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Hello Edited');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final saved = File(p.join(tmp.path, 'content', 'posts', 'notes', 'hello.md')).readAsStringSync();
    expect(saved, contains('title: Hello Edited'));
    expect(saved, contains('## 小标题'));
    // 分类字段属于 frontmatter，不能被文件所在目录覆盖
    expect(saved, contains('dir: android/framework'));
  });

  test('移动文章不覆盖 frontmatter 分类', () {
    final repo = BlogRepo(tmp.path);
    repo.movePost('notes', 'hello', '');

    final moved = File(p.join(tmp.path, 'content', 'posts', 'hello.md'));
    expect(moved.existsSync(), isTrue);
    expect(File(p.join(tmp.path, 'content', 'posts', 'notes', 'hello.md')).existsSync(), isFalse);
    expect(moved.readAsStringSync(), contains('dir: android/framework'));
  });

  test('目录改名只同步与旧路径匹配的 dir 字段', () {
    final repo = BlogRepo(tmp.path);
    File(p.join(tmp.path, 'content', 'posts', 'notes', 'linked.md')).writeAsStringSync(
      '---\ntitle: Linked\ndir: notes\n---\n\nbody',
    );

    repo.renameDir('notes', 'notes2');

    final decoupled = File(p.join(tmp.path, 'content', 'posts', 'notes2', 'hello.md')).readAsStringSync();
    expect(decoupled, contains('dir: android/framework'));

    final linked = File(p.join(tmp.path, 'content', 'posts', 'notes2', 'linked.md')).readAsStringSync();
    expect(linked, contains('dir: notes2'));
  });

  testWidgets('右键新建文章', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('notes'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('新建文章'), findsOneWidget);

    await tester.tap(find.text('新建文章'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'new-post');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(File(p.join(tmp.path, 'content', 'posts', 'notes', 'new-post.md')).existsSync(), isTrue);
  });

  testWidgets('站点配置页读取三个配置文件', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('站点配置'));
    await tester.pumpAndSettle();

    expect(find.text(r'$ cat site.json'), findsOneWidget);
    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('工程师'), findsOneWidget);

    await tester.tap(find.text('保存全部'));
    await tester.pumpAndSettle();

    final about = File(p.join(tmp.path, 'config', 'about.json')).readAsStringSync();
    expect(about, contains('至今'));
    expect(about, contains('hi'));
  });
}
