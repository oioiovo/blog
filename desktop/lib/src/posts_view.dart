import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'doc.dart';
import 'editor_view.dart';
import 'repo.dart';
import 'ui.dart';

class _DragData {
  _DragData.post(this.dir, this.slug)
      : isDir = false,
        path = '';

  _DragData.dir(this.path)
      : isDir = true,
        dir = '',
        slug = '';

  final bool isDir;
  final String dir;
  final String slug;
  final String path;
}

enum _CtxKind { dir, file }

class _Ctx {
  _Ctx(this.kind, this.path, this.slug);

  final _CtxKind kind;
  final String path;
  final String slug;
}

class PostsView extends StatefulWidget {
  const PostsView({
    super.key,
    required this.repo,
    required this.onToast,
    required this.onChanged,
  });

  final BlogRepo repo;
  final ValueChanged<String> onToast;

  /// 内容发生变化（保存/删除/移动），用于刷新 git 状态
  final VoidCallback onChanged;

  @override
  State<PostsView> createState() => _PostsViewState();
}

class _PostsViewState extends State<PostsView> {
  final GlobalKey<EditorViewState> _editorKey = GlobalKey<EditorViewState>();

  DirNode _tree = DirNode('', '');
  final Set<String> _expanded = <String>{};
  bool _didInitialExpand = false;
  List<String> _images = const <String>[];

  PostDoc? _doc;
  bool _readme = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final tree = widget.repo.readTree();
    _tree = tree;
    if (!_didInitialExpand) {
      for (final dir in tree.allDirs) {
        if (dir.path.isNotEmpty) _expanded.add(dir.path);
      }
      _didInitialExpand = true;
    }
    _images = widget.repo.listImages();
  }

  void _refresh() => setState(_load);

  // ---------- 打开 ----------

  void _openPost(PostBrief brief) {
    try {
      final doc = widget.repo.readPost(brief.dir, brief.fileSlug);
      setState(() {
        _doc = doc;
        _readme = false;
      });
    } catch (e) {
      widget.onToast('打开失败：$e');
    }
  }

  void _openReadme() {
    setState(() {
      _doc = PostDoc(dir: '', fileSlug: 'README', meta: {}, content: widget.repo.readReadme());
      _readme = true;
    });
  }

  // ---------- 文章/目录操作 ----------

  Future<void> _createPost(String dir) async {
    final name = await promptText(context, title: '新建文章', hint: '文件名，可留空自动生成');
    if (!mounted || name == null) return;
    final raw = name.trim();
    final slug = raw.isEmpty
        ? 'post-${DateTime.now().millisecondsSinceEpoch ~/ 1000}'
        : slugify(raw).isEmpty
            ? raw
            : slugify(raw);
    try {
      final doc = PostDoc(dir: dir, fileSlug: slug, meta: <String, String>{}, content: '');
      doc.applyMeta(title: slug, summary: '', date: todayIso(), tags: const [], dir: dir);
      widget.repo.writePost(doc);
      _expanded.add(dir);
      setState(() {
        _doc = widget.repo.readPost(dir, slug);
        _readme = false;
      });
      _refresh();
      widget.onChanged();
      widget.onToast('已创建 $slug.md');
    } catch (e) {
      widget.onToast('创建失败：$e');
    }
  }

  Future<void> _createDir(String parent) async {
    final input = await promptText(
      context,
      title: '新建目录',
      initial: parent.isEmpty ? '' : '$parent/',
      hint: '例如 frontend/vue',
    );
    if (!mounted || input == null) return;
    final rel = input.trim().replaceAll('\\', '/').replaceAll(RegExp(r'^/+|/+$'), '');
    if (rel.isEmpty) return;
    try {
      widget.repo.createDir(rel);
      final parentPath = rel.contains('/') ? rel.substring(0, rel.lastIndexOf('/')) : '';
      if (parentPath.isNotEmpty) _expanded.add(parentPath);
      _refresh();
      widget.onToast('目录已创建');
    } catch (e) {
      widget.onToast('创建失败：$e');
    }
  }

  Future<void> _renameDir(String oldPath) async {
    final input = await promptText(context, title: '重命名目录', initial: oldPath);
    if (!mounted || input == null) return;
    final newPath = input.trim().replaceAll('\\', '/').replaceAll(RegExp(r'^/+|/+$'), '');
    if (newPath.isEmpty || newPath == oldPath) return;
    try {
      widget.repo.renameDir(oldPath, newPath);
      _refresh();
      widget.onChanged();
      widget.onToast('目录已重命名为 $newPath');
    } catch (e) {
      widget.onToast('重命名失败：$e');
    }
  }

  Future<void> _deleteDir(String path) async {
    final ok = await confirmDialog(context, '删除目录 "$path" 及其所有文章？');
    if (!mounted || !ok) return;
    try {
      widget.repo.deleteDir(path);
      _refresh();
      widget.onChanged();
      widget.onToast('目录已删除');
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  Future<void> _renamePost(String dir, String slug) async {
    final input = await promptText(context, title: '重命名文章', initial: slug, hint: '新的文件名（不含 .md）');
    if (!mounted || input == null) return;
    final newSlug = input.trim().replaceAll(RegExp(r'\.md$', caseSensitive: false), '');
    if (newSlug.isEmpty || newSlug == slug) return;
    try {
      final doc = widget.repo.readPost(dir, slug);
      doc.fileSlug = newSlug;
      widget.repo.writePost(doc, oldDir: dir, oldSlug: slug);
      if (_doc != null && _doc!.fileSlug == slug && _doc!.dir == dir) {
        setState(() => _doc = widget.repo.readPost(dir, newSlug));
      }
      _refresh();
      widget.onChanged();
      widget.onToast('已重命名为 $newSlug.md');
    } catch (e) {
      widget.onToast('重命名失败：$e');
    }
  }

  Future<void> _movePost(String dir, String slug) async {
    final input = await promptText(context, title: '移动到目录', initial: dir, hint: '留空表示根目录');
    if (!mounted || input == null) return;
    final target = input.trim().replaceAll('\\', '/').replaceAll(RegExp(r'^/+|/+$'), '');
    if (target == dir) return;
    try {
      widget.repo.movePost(dir, slug, target);
      if (_doc != null && _doc!.fileSlug == slug && _doc!.dir == dir) {
        setState(() => _doc = widget.repo.readPost(target, slug));
      }
      _expanded.add(target);
      _refresh();
      widget.onChanged();
      widget.onToast('已移动到 ${target.isEmpty ? '根目录' : target}');
    } catch (e) {
      widget.onToast('移动失败：$e');
    }
  }

  Future<void> _importMarkdown(String dir) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['md', 'markdown'],
      dialogTitle: '选择 Markdown 文件',
    );
    if (files.isEmpty) return;
    var count = 0;
    for (final file in files) {
      try {
        final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
        final parsed = splitFrontmatter(text);
        final base = file.name.replaceAll(RegExp(r'\.(md|markdown)$', caseSensitive: false), '');
        final slug = slugify(base).isEmpty ? 'post-${DateTime.now().millisecondsSinceEpoch ~/ 1000}' : slugify(base);
        final doc = PostDoc(dir: dir, fileSlug: slug, meta: parsed.meta, content: parsed.body.trimLeft());
        final importedDir = doc.meta['dir'];
        doc.applyMeta(
          title: (doc.meta['title'] ?? '').isEmpty ? slug : doc.meta['title']!,
          summary: doc.meta['summary'] ?? '',
          date: (doc.meta['date'] ?? '').isEmpty ? todayIso() : doc.meta['date']!,
          tags: parseTags(doc.meta['tags']),
          // 导入时保留文件自带的分类，没有才回落到所在目录
          dir: importedDir == null || importedDir.isEmpty ? dir : importedDir,
        );
        widget.repo.writePost(doc);
        count++;
      } catch (_) {
        // 单个文件失败不影响其余导入
      }
    }
    _refresh();
    widget.onChanged();
    widget.onToast('已导入 $count 篇文章');
  }

  // ---------- 拖拽 ----------

  bool _accepts(_DragData data, String targetDir) {
    if (data.isDir) {
      if (data.path.isEmpty || data.path == targetDir) return false;
      if (targetDir.startsWith('${data.path}/')) return false;
      final parent = data.path.contains('/') ? data.path.substring(0, data.path.lastIndexOf('/')) : '';
      return parent != targetDir;
    }
    return data.dir != targetDir;
  }

  void _handleDrop(_DragData data, String targetDir) {
    try {
      if (data.isDir) {
        final leaf = data.path.split('/').last;
        final newPath = targetDir.isEmpty ? leaf : '$targetDir/$leaf';
        if (newPath == data.path) return;
        widget.repo.renameDir(data.path, newPath);
        widget.onToast('已移动到 $newPath');
      } else {
        widget.repo.movePost(data.dir, data.slug, targetDir);
        if (_doc != null && _doc!.fileSlug == data.slug && _doc!.dir == data.dir) {
          setState(() => _doc = widget.repo.readPost(targetDir, data.slug));
        }
        widget.onToast('已移动到 ${targetDir.isEmpty ? '根目录' : targetDir}');
      }
      _expanded.add(targetDir);
      _refresh();
      widget.onChanged();
    } catch (e) {
      widget.onToast('移动失败：$e');
    }
  }

  // ---------- 右键菜单 ----------

  Future<void> _showMenu(Offset position, _Ctx ctx) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final items = <PopupMenuEntry<String>>[];
    if (ctx.kind == _CtxKind.dir) {
      items.addAll([
        _menuItem('new-post', '新建文章'),
        _menuItem('new-dir', '新建目录'),
        _menuItem('upload', '上传文章'),
        const PopupMenuDivider(),
      ]);
      if (ctx.path.isNotEmpty) {
        items.add(_menuItem('rename', '重命名'));
        items.add(_menuItem('delete', '删除', danger: true));
      }
    } else {
      items.addAll([
        _menuItem('rename', '重命名'),
        _menuItem('move', '移动到...'),
        const PopupMenuDivider(),
        _menuItem('delete', '删除', danger: true),
      ]);
    }
    final rect = Rect.fromLTWH(position.dx, position.dy, 1, 1);
    final value = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
      items: items,
    );
    if (!mounted || value == null) return;
    switch (value) {
      case 'new-post':
        await _createPost(ctx.path);
      case 'new-dir':
        await _createDir(ctx.path);
      case 'upload':
        await _importMarkdown(ctx.path);
      case 'rename':
        if (ctx.kind == _CtxKind.dir) {
          await _renameDir(ctx.path);
        } else {
          await _renamePost(ctx.path, ctx.slug);
        }
      case 'move':
        await _movePost(ctx.path, ctx.slug);
      case 'delete':
        if (ctx.kind == _CtxKind.dir) {
          await _deleteDir(ctx.path);
        } else {
          await _deletePost(ctx.path, ctx.slug);
        }
    }
  }

  PopupMenuItem<String> _menuItem(String value, String label, {bool danger = false}) {
    return PopupMenuItem<String>(
      value: value,
      height: 34,
      child: Text(label, style: mono(size: 13, color: danger ? Tone.danger : Tone.fg)),
    );
  }

  Future<void> _deletePost(String dir, String slug) async {
    final ok = await confirmDialog(context, '删除文章 "$slug.md"？');
    if (!mounted || !ok) return;
    try {
      widget.repo.deletePost(dir, slug);
      if (_doc != null && _doc!.fileSlug == slug && _doc!.dir == dir) {
        setState(() {
          _doc = null;
          _readme = false;
        });
      }
      _refresh();
      widget.onChanged();
      widget.onToast('已删除');
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  // ---------- 图片 ----------

  Future<void> _uploadImages() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
      dialogTitle: '选择图片',
    );
    if (files.isEmpty) return;
    var count = 0;
    for (final file in files) {
      final name = file.name.replaceAll(RegExp(r'[^\w.\-\u4e00-\u9fa5]'), '');
      if (name.isEmpty) continue;
      widget.repo.saveImage(name, await file.readAsBytes());
      count++;
    }
    _refresh();
    widget.onToast('已上传 $count 张图片');
  }

  void _insertImage(String name) {
    final editor = _editorKey.currentState;
    if (editor == null) {
      widget.onToast('请先打开一篇文章');
      return;
    }
    editor.insertAtCursor('\n![$name](${widget.repo.imageUrl(name)})\n');
    widget.onToast('已插入图片');
  }

  Future<void> _deleteImage(String name) async {
    final ok = await confirmDialog(context, '删除图片 $name？');
    if (!mounted || !ok) return;
    widget.repo.deleteImage(name);
    _refresh();
    widget.onToast('图片已删除');
  }

  // ---------- 构建 ----------

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _sidebar(),
        Expanded(child: _editorArea()),
      ],
    );
  }

  Widget _sidebar() {
    return Container(
      width: 288,
      decoration: const BoxDecoration(
        color: Tone.card,
        border: Border(right: BorderSide(color: Tone.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: TreeRow(
              depth: 0,
              onTap: _openReadme,
              child: Row(
                children: [
                  const Icon(Icons.article_outlined, size: 14, color: Tone.mutedFg),
                  const SizedBox(width: 6),
                  Expanded(child: Text('README.md', style: mono(size: 12.5))),
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Tone.border),
                bottom: BorderSide(color: Tone.border),
              ),
            ),
            child: Text('content/posts', style: mono(size: 11, color: Tone.mutedFg)),
          ),
          Expanded(child: _treeList()),
          _imageSection(),
        ],
      ),
    );
  }

  Widget _treeList() {
    return DragTarget<_DragData>(
      onWillAcceptWithDetails: (details) => _accepts(details.data, ''),
      onAcceptWithDetails: (details) => _handleDrop(details.data, ''),
      builder: (context, candidate, rejected) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTapDown: (details) =>
              _showMenu(details.globalPosition, _Ctx(_CtxKind.dir, '', '')),
          child: Container(
            color: candidate.isEmpty ? Colors.transparent : Tone.accent.withValues(alpha: 0.25),
            child: ListView(
              padding: const EdgeInsets.all(4),
              children: _rows(_tree, 0),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _rows(DirNode node, int depth) {
    final widgets = <Widget>[];
    for (final dir in node.dirs) {
      final expanded = _expanded.contains(dir.path);
      widgets.add(_dirRow(dir, depth, expanded));
      if (expanded) widgets.addAll(_rows(dir, depth + 1));
    }
    for (final file in node.files) {
      widgets.add(_fileRow(file, depth));
    }
    return widgets;
  }

  Widget _dirRow(DirNode dir, int depth, bool expanded) {
    final row = TreeRow(
      depth: depth,
      onTap: () => setState(() {
        if (expanded) {
          _expanded.remove(dir.path);
        } else {
          _expanded.add(dir.path);
        }
      }),
      onSecondaryTapDown: (details) => _showMenu(details.globalPosition, _Ctx(_CtxKind.dir, dir.path, '')),
      child: Row(
        children: [
          Icon(expanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
              size: 14, color: Tone.mutedFg),
          const SizedBox(width: 2),
          const Icon(Icons.folder_outlined, size: 14, color: Tone.mutedFg),
          const SizedBox(width: 5),
          Expanded(
            child: Text(dir.name,
                style: mono(size: 12.5), overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
        ],
      ),
    );

    return DragTarget<_DragData>(
      onWillAcceptWithDetails: (details) => _accepts(details.data, dir.path),
      onAcceptWithDetails: (details) => _handleDrop(details.data, dir.path),
      builder: (context, candidate, rejected) {
        return Container(
          color: candidate.isEmpty ? Colors.transparent : Tone.accent.withValues(alpha: 0.3),
          child: Draggable<_DragData>(
            data: _DragData.dir(dir.path),
            feedback: _dragFeedback(dir.name),
            childWhenDragging: Opacity(opacity: 0.35, child: row),
            child: row,
          ),
        );
      },
    );
  }

  Widget _fileRow(PostBrief file, int depth) {
    final active = _doc != null && !_readme && _doc!.fileSlug == file.fileSlug && _doc!.dir == file.dir;
    final row = TreeRow(
      depth: depth,
      active: active,
      onTap: () => _openPost(file),
      onSecondaryTapDown: (details) =>
          _showMenu(details.globalPosition, _Ctx(_CtxKind.file, file.dir, file.fileSlug)),
      child: Row(
        children: [
          const SizedBox(width: 16),
          const Icon(Icons.description_outlined, size: 13, color: Tone.mutedFg),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              '${file.fileSlug}.md',
              style: mono(size: 12.5),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );

    return DragTarget<_DragData>(
      onWillAcceptWithDetails: (details) => false,
      builder: (context, candidate, rejected) {
        return Draggable<_DragData>(
          data: _DragData.post(file.dir, file.fileSlug),
          feedback: _dragFeedback('${file.fileSlug}.md'),
          childWhenDragging: Opacity(opacity: 0.35, child: row),
          child: row,
        );
      },
    );
  }

  Widget _dragFeedback(String label) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Tone.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label, style: mono(size: 12, color: Colors.white)),
      ),
    );
  }

  Widget _imageSection() {
    return Container(
      height: 168,
      decoration: const BoxDecoration(
        color: Tone.card,
        border: Border(top: BorderSide(color: Tone.border)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Tone.border)),
            ),
            child: Row(
              children: [
                Expanded(child: Text('~/images', style: mono(size: 11, color: Tone.mutedFg))),
                InkWell(
                  onTap: _uploadImages,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text('+ 上传', style: mono(size: 11, color: Tone.primary)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _images.isEmpty
                ? Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('无图片', style: mono(size: 11, color: Tone.mutedFg)),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    itemCount: _images.length,
                    itemBuilder: (context, index) {
                      final name = _images[index];
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: InkWell(
                          onTap: () => _insertImage(name),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Row(
                              children: [
                                const Icon(Icons.image_outlined, size: 13, color: Tone.mutedFg),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(name,
                                      style: mono(size: 11.5),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1),
                                ),
                                InkWell(
                                  onTap: () => _deleteImage(name),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Text('×', style: mono(size: 13, color: Tone.mutedFg)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _editorArea() {
    if (_readme && _doc != null) {
      return EditorView(
        key: const ValueKey('readme'),
        repo: widget.repo,
        doc: _doc,
        readme: true,
        onSaved: (_) {
          _refresh();
          widget.onChanged();
        },
        onDeleted: () {},
        onToast: widget.onToast,
        onImagesChanged: _refresh,
      );
    }
    final doc = _doc;
    if (doc != null) {
      return EditorView(
        key: ValueKey('post:${doc.dir}/${doc.fileSlug}'),
        repo: widget.repo,
        doc: doc,
        onSaved: (saved) {
          setState(() => _doc = saved);
          _refresh();
          widget.onChanged();
        },
        onDeleted: () {
          setState(() {
            _doc = null;
            _readme = false;
          });
          _refresh();
          widget.onChanged();
        },
        onToast: widget.onToast,
        onImagesChanged: _refresh,
      );
    }
    return Center(
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(text: '\$ ', style: mono(size: 13, color: Tone.primary)),
            TextSpan(text: 'select a post to edit', style: mono(size: 13, color: Tone.mutedFg)),
          ],
        ),
      ),
    );
  }
}
