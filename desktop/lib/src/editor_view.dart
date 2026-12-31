import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import 'doc.dart';
import 'repo.dart';
import 'ui.dart';

enum EditorMode { edit, split, preview }

class EditorView extends StatefulWidget {
  const EditorView({
    super.key,
    required this.repo,
    required this.onSaved,
    required this.onDeleted,
    required this.onToast,
    required this.onImagesChanged,
    this.doc,
    this.newDir = '',
    this.readme = false,
  });

  final BlogRepo repo;

  /// 已存在的文章；为 null 表示新建
  final PostDoc? doc;
  final String newDir;
  final bool readme;
  final ValueChanged<PostDoc> onSaved;
  final VoidCallback onDeleted;
  final ValueChanged<String> onToast;
  final VoidCallback onImagesChanged;

  @override
  State<EditorView> createState() => EditorViewState();
}

class EditorViewState extends State<EditorView> {
  late final TextEditingController _title;
  late final TextEditingController _slug;
  late final TextEditingController _date;
  late final TextEditingController _tags;
  late final TextEditingController _summary;
  late final TextEditingController _dir;
  late final TextEditingController _content;

  EditorMode _mode = EditorMode.split;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final doc = widget.doc;
    _title = TextEditingController(text: doc?.meta['title'] ?? '');
    _slug = TextEditingController(text: doc?.fileSlug ?? '');
    _date = TextEditingController(text: doc?.meta['date'] ?? (widget.readme ? '' : todayIso()));
    _tags = TextEditingController(text: (doc?.tags ?? const <String>[]).join(', '));
    _summary = TextEditingController(text: doc?.summary ?? '');
    // 分类 dir 与文件实际位置解耦：初值取 frontmatter 的 dir，新建文章时沿用所在目录
    _dir = TextEditingController(text: doc?.meta['dir'] ?? (doc == null ? widget.newDir : ''));
    _content = TextEditingController(text: doc?.content ?? '');
    _content.addListener(_onContentChanged);
  }

  @override
  void dispose() {
    _content.removeListener(_onContentChanged);
    _title.dispose();
    _slug.dispose();
    _date.dispose();
    _tags.dispose();
    _summary.dispose();
    _dir.dispose();
    _content.dispose();
    super.dispose();
  }

  void _onContentChanged() {
    if (mounted) setState(() {});
  }

  /// 供侧栏插入图片等外部内容使用
  void insertAtCursor(String text) {
    final value = _content.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final updated = value.text.replaceRange(start, end, text);
    _content.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.readme) {
        widget.repo.writeReadme(_content.text);
        widget.onToast('README.md 已保存');
        widget.onSaved(PostDoc(dir: '', fileSlug: 'README', meta: {}, content: _content.text));
        return;
      }

      final titleText = _title.text.trim();
      var slugText = _slug.text.trim().replaceAll('\\', '').replaceAll('/', '');
      if (slugText.isEmpty) slugText = slugify(titleText);
      if (slugText.isEmpty) slugText = 'post-${DateTime.now().millisecondsSinceEpoch ~/ 1000}';

      // 文件落在实际目录，frontmatter 的 dir 只表示分类，两者互不覆盖
      final physicalDir = widget.doc?.dir ?? widget.newDir;
      final categoryText = _dir.text.trim().replaceAll('\\', '/');
      final doc = PostDoc(
        dir: physicalDir,
        fileSlug: slugText,
        meta: Map<String, String>.of(widget.doc?.meta ?? <String, String>{}),
        content: _content.text,
      );
      doc.applyMeta(
        title: titleText.isEmpty ? slugText : titleText,
        summary: _summary.text.trim(),
        date: _date.text.trim(),
        tags: _tags.text
            .split(',')
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        dir: categoryText,
      );
      widget.repo.writePost(doc, oldDir: widget.doc?.dir, oldSlug: widget.doc?.fileSlug);
      widget.onToast('已保存');
      widget.onSaved(doc);
    } catch (e) {
      widget.onToast('保存失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (widget.readme) {
      widget.onToast('README.md 不可删除');
      return;
    }
    final doc = widget.doc;
    if (doc == null) {
      widget.onToast('尚未保存的文章无需删除');
      return;
    }
    final ok = await confirmDialog(context, '删除文章 "${doc.fileSlug}.md"？');
    if (!ok) return;
    try {
      widget.repo.deletePost(doc.dir, doc.fileSlug);
      widget.onToast('已删除');
      widget.onDeleted();
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  Future<void> _pickImage() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
      dialogTitle: '选择图片',
    );
    if (files.isEmpty) return;
    var inserted = 0;
    for (final file in files) {
      final name = file.name.replaceAll(RegExp(r'[^\w.\-\u4e00-\u9fa5]'), '');
      if (name.isEmpty) continue;
      final bytes = await file.readAsBytes();
      widget.repo.saveImage(name, bytes);
      insertAtCursor('\n![$name](${widget.repo.imageUrl(name)})\n');
      inserted++;
    }
    if (inserted > 0) {
      widget.onToast('已插入 $inserted 张图片');
      widget.onImagesChanged();
    }
  }

  String get _stats {
    final text = _content.text;
    final words = wordCount(text);
    final minutes = (words / 300).ceil();
    return '$words 字 · 约 ${minutes < 1 ? 1 : minutes} 分钟';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _toolbar(),
        if (!widget.readme) _metaPanel(),
        Expanded(child: _contentArea()),
      ],
    );
  }

  Widget _toolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: const BoxDecoration(
        color: Tone.card,
        border: Border(bottom: BorderSide(color: Tone.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.readme ? 'README.md · $_stats' : _stats,
              style: mono(size: 12, color: Tone.mutedFg),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          _outlineButton(icon: Icons.image_outlined, label: '图片', onTap: _pickImage),
          const SizedBox(width: 10),
          _modeSwitch(),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: Tone.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              minimumSize: Size.zero,
            ),
            child: Text('保存', style: mono(size: 13, color: Colors.white)),
          ),
          const SizedBox(width: 8),
          _outlineButton(
            icon: Icons.delete_outline,
            label: '删除',
            color: Tone.danger,
            onTap: _delete,
          ),
        ],
      ),
    );
  }

  Widget _outlineButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = Tone.fg,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          border: Border.all(color: color == Tone.danger ? Tone.danger : Tone.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label, style: mono(size: 12, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _modeSwitch() {
    Widget item(String label, EditorMode mode) {
      final active = _mode == mode;
      return InkWell(
        onTap: () => setState(() => _mode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          color: active ? Tone.primary : Colors.transparent,
          child: Text(
            label,
            style: mono(size: 12, color: active ? Colors.white : Tone.fg),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Tone.border),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item('编辑', EditorMode.edit),
          Container(width: 1, height: 14, color: Tone.border),
          item('分屏', EditorMode.split),
          Container(width: 1, height: 14, color: Tone.border),
          item('预览', EditorMode.preview),
        ],
      ),
    );
  }

  Widget _field(String hint, TextEditingController controller) {
    return TextField(
      controller: controller,
      style: mono(size: 12),
      decoration: InputDecoration(hintText: hint),
    );
  }

  Widget _metaPanel() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
      decoration: const BoxDecoration(
        color: Tone.card,
        border: Border(bottom: BorderSide(color: Tone.border)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _title,
            style: sans(size: 18, weight: FontWeight.w600),
            decoration: const InputDecoration(
              hintText: '标题',
              border: UnderlineInputBorder(borderSide: BorderSide(color: Tone.border)),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Tone.border)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Tone.primary)),
              contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _field('slug（文件名）', _slug)),
              const SizedBox(width: 8),
              Expanded(child: _field('date 2026-01-01', _date)),
              const SizedBox(width: 8),
              Expanded(child: _field('tags，逗号分隔', _tags)),
              const SizedBox(width: 8),
              Expanded(child: _field('分类 dir，如 android/framework', _dir)),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _summary,
            style: sans(size: 12),
            maxLines: 1,
            decoration: const InputDecoration(hintText: '摘要'),
          ),
        ],
      ),
    );
  }

  Widget _contentArea() {
    switch (_mode) {
      case EditorMode.edit:
        return _editorPane();
      case EditorMode.preview:
        return _previewPane();
      case EditorMode.split:
        return Row(
          children: [
            Expanded(child: _editorPane()),
            Container(width: 1, color: Tone.border),
            Expanded(child: _previewPane()),
          ],
        );
    }
  }

  Widget _editorPane() {
    return TextField(
      controller: _content,
      maxLines: null,
      expands: true,
      textAlignVertical: TextAlignVertical.top,
      style: mono(size: 13.5, height: 1.75),
      cursorWidth: 2,
      decoration: const InputDecoration(
        hintText: '// write markdown here',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: EdgeInsets.all(20),
      ),
    );
  }

  Widget _previewPane() {
    return Container(
      color: Colors.white,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 80),
        child: MarkdownBody(
          data: _content.text,
          selectable: true,
          styleSheet: markdownSheet(),
          onTapLink: (text, href, title) {},
          sizedImageBuilder: (config) => _buildImage(config.uri.toString()),
        ),
      ),
    );
  }

  Widget _buildImage(String ref) {
    final localPath = widget.repo.localImagePath(ref);
    if (localPath != null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Image.file(File(localPath), fit: BoxFit.contain),
      );
    }
    if (ref.startsWith('http://') || ref.startsWith('https://')) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Image.network(
          ref,
          errorBuilder: (_, _, _) => _missingImage(ref),
        ),
      );
    }
    return _missingImage(ref);
  }

  Widget _missingImage(String ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Tone.muted,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text('图片缺失：$ref', style: mono(size: 12, color: Tone.mutedFg)),
    );
  }
}
