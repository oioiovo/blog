import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'doc.dart';

class PublishResult {
  PublishResult({required this.ok, required this.message});

  final bool ok;
  final String message;
}

class _Proc {
  _Proc(this.ok, this.out, this.err);

  final bool ok;
  final String out;
  final String err;
}

/// 博客仓库访问层：所有读写都走 dart:io，不依赖本地 HTTP 服务。
class BlogRepo {
  BlogRepo(this.root);

  /// 仓库根目录的绝对路径
  final String root;

  static const List<String> tracked = [
    'content/posts/',
    'content/README.md',
    'config/',
    'lib/',
    'app/',
    'components/',
    'public/images/',
  ];

  String get postsPath => p.join(root, 'content', 'posts');
  String get imagesPath => p.join(root, 'public', 'images');
  String get readmePath => p.join(root, 'content', 'README.md');
  String configPath(String name) => p.join(root, 'config', '$name.json');

  // ---------- 仓库定位 ----------

  /// 依次尝试：环境变量 BLOG_REPO → 上次选择 → 当前目录向上 → 可执行文件向上。
  static Future<BlogRepo?> locate() async {
    final env = Platform.environment['BLOG_REPO'];
    if (env != null && env.isNotEmpty && _looksLikeRepo(env)) {
      return BlogRepo(p.normalize(env));
    }

    final saved = await _readSavedRoot();
    if (saved != null && _looksLikeRepo(saved)) return BlogRepo(saved);

    final cwd = Directory.current.path;
    final fromCwd = _walkUp(cwd, 6);
    if (fromCwd != null) return BlogRepo(fromCwd);

    final exeDir = p.dirname(Platform.resolvedExecutable);
    final fromExe = _walkUp(exeDir, 4);
    if (fromExe != null) return BlogRepo(fromExe);

    return null;
  }

  static Future<void> remember(String path) async {
    final file = _savedRootFile();
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode({'repoRoot': path}));
    } catch (_) {
      // 配置写入失败不影响主流程
    }
  }

  static File? _savedRootFile() {
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home == null || home.isEmpty) return null;
    return File(p.join(home, '.blog_admin.json'));
  }

  static Future<String?> _readSavedRoot() async {
    final file = _savedRootFile();
    if (file == null || !file.existsSync()) return null;
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is Map && data['repoRoot'] is String) {
        return data['repoRoot'] as String;
      }
    } catch (_) {
      // 忽略损坏的配置文件
    }
    return null;
  }

  static bool _looksLikeRepo(String dir) {
    final d = Directory(dir);
    if (!d.existsSync()) return false;
    return Directory(p.join(dir, 'content', 'posts')).existsSync() &&
        Directory(p.join(dir, 'config')).existsSync();
  }

  static bool isValidRoot(String dir) => _looksLikeRepo(dir);

  static String? _walkUp(String start, int levels) {
    var dir = p.normalize(start);
    for (var i = 0; i <= levels; i++) {
      if (_looksLikeRepo(dir)) return dir;
      final parent = p.dirname(dir);
      if (parent == dir) break;
      dir = parent;
    }
    return null;
  }

  // ---------- 路径安全 ----------

  String postFile(String dir, String fileSlug) {
    final base = p.normalize(postsPath);
    final target = p.normalize(p.joinAll([base, ...dir.split('/').where((s) => s.isNotEmpty), '$fileSlug.md']));
    if (!p.isWithin(base, target)) {
      throw const FileSystemException('非法的文章路径');
    }
    return target;
  }

  String dirPath(String rel) {
    final base = p.normalize(postsPath);
    final target = p.normalize(p.joinAll([base, ...rel.split('/').where((s) => s.isNotEmpty)]));
    if (!p.isWithin(base, target) && target != base) {
      throw const FileSystemException('非法的目录路径');
    }
    return target;
  }

  // ---------- 文章树 ----------

  DirNode readTree() {
    final root = DirNode('', '');
    _fill(root, postsPath);
    return root;
  }

  void _fill(DirNode node, String absDir) {
    final dir = Directory(absDir);
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync(followLinks: false)) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;
      if (entity is Directory) {
        final child = DirNode(name, node.path.isEmpty ? name : '${node.path}/$name');
        _fill(child, entity.path);
        node.dirs.add(child);
      } else if (entity is File && name.toLowerCase().endsWith('.md')) {
        final parsed = splitFrontmatter(_readText(entity.path));
        final fileSlug = name.substring(0, name.length - 3);
        final title = parsed.meta['title'];
        node.files.add(PostBrief(
          dir: node.path,
          fileSlug: fileSlug,
          title: title == null || title.isEmpty ? fileSlug : title,
          date: parsed.meta['date'] ?? '',
        ));
      }
    }
    node.dirs.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    node.files.sort((a, b) => b.date.compareTo(a.date));
  }

  PostDoc readPost(String dir, String fileSlug) {
    final parsed = splitFrontmatter(_readText(postFile(dir, fileSlug)));
    return PostDoc(
      dir: dir,
      fileSlug: fileSlug,
      meta: parsed.meta,
      content: parsed.body,
    );
  }

  void writePost(PostDoc doc, {String? oldDir, String? oldSlug}) {
    final target = postFile(doc.dir, doc.fileSlug);
    File(target).parent.createSync(recursive: true);
    File(target).writeAsStringSync(buildFrontmatter(doc.meta, doc.content));
    if (oldSlug != null && (oldDir != doc.dir || oldSlug != doc.fileSlug)) {
      final oldFile = File(postFile(oldDir ?? '', oldSlug));
      if (oldFile.existsSync() && p.normalize(oldFile.path) != p.normalize(target)) {
        oldFile.deleteSync();
      }
    }
  }

  void deletePost(String dir, String fileSlug) {
    final file = File(postFile(dir, fileSlug));
    if (file.existsSync()) file.deleteSync();
  }

  /// 移动文章到另一个目录：只改文件位置，不动 frontmatter 的逻辑分类
  void movePost(String dir, String fileSlug, String targetDir) {
    final doc = readPost(dir, fileSlug);
    doc.dir = targetDir;
    writePost(doc, oldDir: dir, oldSlug: fileSlug);
  }

  void createDir(String rel) {
    if (rel.trim().isEmpty) throw const FileSystemException('目录名不能为空');
    Directory(dirPath(rel)).createSync(recursive: true);
  }

  void renameDir(String oldRel, String newRel) {
    final from = Directory(dirPath(oldRel));
    if (!from.existsSync()) throw const FileSystemException('目录不存在');
    final to = dirPath(newRel);
    Directory(to).parent.createSync(recursive: true);
    from.renameSync(to);
    _rewriteDirField(Directory(to), oldRel, newRel);
  }

  /// 目录改名后，仅更新 dir 字段原本就等于旧路径的文章，
  /// 避免把「逻辑分类」误改成物理路径。
  void _rewriteDirField(Directory dir, String oldRel, String newRel) {
    for (final entity in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.toLowerCase().endsWith('.md')) continue;
      final parsed = splitFrontmatter(_readText(entity.path));
      final current = parsed.meta['dir'];
      if (current == null) continue;
      final suffix = p.relative(p.dirname(entity.path), from: dir.path).replaceAll('\\', '/');
      final oldPath = (suffix.isEmpty || suffix == '.') ? oldRel : '$oldRel/$suffix';
      if (current != oldPath) continue;
      parsed.meta['dir'] = (suffix.isEmpty || suffix == '.') ? newRel : '$newRel/$suffix';
      entity.writeAsStringSync(buildFrontmatter(parsed.meta, parsed.body));
    }
  }

  void deleteDir(String rel) {
    final dir = Directory(dirPath(rel));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }

  // ---------- 图片 ----------

  List<String> listImages() {
    final dir = Directory(imagesPath);
    if (!dir.existsSync()) return const [];
    final names = dir
        .listSync()
        .whereType<File>()
        .map((f) => p.basename(f.path))
        .where((n) => RegExp(r'\.(png|jpe?g|gif|webp|svg)$', caseSensitive: false).hasMatch(n))
        .toList()
      ..sort();
    return names;
  }

  void saveImage(String name, List<int> bytes) {
    final dir = Directory(imagesPath)..createSync(recursive: true);
    File(p.join(dir.path, name)).writeAsBytesSync(bytes);
  }

  void deleteImage(String name) {
    final file = File(p.join(imagesPath, p.basename(name)));
    if (file.existsSync()) file.deleteSync();
  }

  /// 把 Markdown 里的图片引用解析成本地绝对路径，网络图片返回 null。
  String? localImagePath(String ref) {
    if (ref.startsWith('http://') || ref.startsWith('https://') || ref.startsWith('data:')) {
      return null;
    }
    var path = ref;
    if (path.startsWith('file://')) {
      try {
        path = Uri.parse(path).toFilePath();
      } catch (_) {
        return null;
      }
    }
    path = path.split('#').first.split('?').first;
    const marker = 'images/';
    final idx = path.indexOf(marker);
    final name = p.basename(idx >= 0 ? path.substring(idx + marker.length) : path);
    if (name.isEmpty) return null;
    final candidate = p.join(imagesPath, name);
    return File(candidate).existsSync() ? candidate : null;
  }

  String imageUrl(String name) => '/blog/images/$name';

  // ---------- README ----------

  String readReadme() => _readText(readmePath);

  void writeReadme(String content) {
    File(readmePath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  // ---------- 站点配置 ----------

  dynamic readConfig(String name) {
    final file = File(configPath(name));
    if (!file.existsSync()) return null;
    final text = file.readAsStringSync();
    if (text.trim().isEmpty) return null;
    return jsonDecode(text);
  }

  void writeConfig(String name, dynamic value) {
    final file = File(configPath(name));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(value)}\n');
  }

  // ---------- git ----------

  String? _gitExecutable;

  String _git() {
    final cached = _gitExecutable;
    if (cached != null) return cached;
    final candidates = <String>[
      if (Platform.isWindows) ...<String>[
        r'C:\Program Files\Git\cmd\git.exe',
        r'C:\Program Files (x86)\Git\cmd\git.exe',
      ] else ...<String>[
        '/usr/bin/git',
        '/usr/local/bin/git',
        '/opt/homebrew/bin/git',
      ],
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return _gitExecutable = c;
    }
    return _gitExecutable = 'git';
  }

  Future<_Proc> _runGit(List<String> args) async {
    try {
      final result = await Process.run(
        _git(),
        args,
        workingDirectory: root,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      return _Proc(
        result.exitCode == 0,
        result.stdout.toString(),
        result.stderr.toString(),
      );
    } on ProcessException catch (e) {
      return _Proc(false, '', '无法执行 git：${e.message}');
    }
  }

  Future<List<String>> trackedChanges() async {
    final res = await _runGit(['status', '--porcelain']);
    if (!res.ok) return const [];
    return res.out
        .split('\n')
        .where((line) => line.trim().isNotEmpty && line.length > 3)
        .map((line) => line.substring(3).trim().replaceAll('"', ''))
        .where((path) => tracked.any((t) => path.startsWith(t)))
        .toList();
  }

  Future<PublishResult> publish() async {
    final changed = await trackedChanges();
    if (changed.isEmpty) {
      return PublishResult(ok: true, message: '没有需要发布的改动');
    }
    for (final path in tracked) {
      await _runGit(['add', path]);
    }
    final commit = await _runGit([
      'commit',
      '-m',
      'chore: publish ${changed.length} file(s) at ${_stamp()}',
    ]);
    if (!commit.ok && !commit.out.contains('nothing to commit')) {
      return PublishResult(ok: false, message: _firstLine(commit.err));
    }
    final push = await _runGit(['push', 'origin', 'main']);
    if (!push.ok) {
      return PublishResult(ok: false, message: _firstLine(push.err));
    }
    return PublishResult(ok: true, message: '已提交并推送 ${changed.length} 个文件');
  }

  static String _firstLine(String s) {
    final lines = s.split('\n').where((l) => l.trim().isNotEmpty).toList();
    return lines.isEmpty ? '未知错误' : lines.last.trim();
  }

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}:${two(n.minute)}:${two(n.second)}';
  }

  String _readText(String path) {
    final file = File(path);
    if (!file.existsSync()) return '';
    try {
      return file.readAsStringSync();
    } on FileSystemException {
      // 非 UTF-8 内容按 latin1 兜底，避免整树读取崩溃
      return latin1.decode(file.readAsBytesSync(), allowInvalid: true);
    }
  }
}
