import 'package:flutter/material.dart';

import 'repo.dart';
import 'ui.dart';

class _SiteField {
  _SiteField(this.key, this.original, this.controller);

  final String key;
  final dynamic original;
  final TextEditingController controller;
}

class _ProjectRow {
  _ProjectRow(this.original) {
    href = TextEditingController(text: '${original['href'] ?? ''}');
    showStars = original['showStars'] != false;
  }

  final Map<String, dynamic> original;
  late final TextEditingController href;
  late bool showStars;

  void dispose() => href.dispose();
}

class _StackRow {
  _StackRow(String group, String items)
      : group = TextEditingController(text: group),
        items = TextEditingController(text: items);

  final TextEditingController group;
  final TextEditingController items;

  void dispose() {
    group.dispose();
    items.dispose();
  }
}

class _ExpRow {
  _ExpRow({
    required String start,
    required String end,
    required this.present,
    required String role,
    required String org,
  })  : start = TextEditingController(text: start),
        end = TextEditingController(text: end),
        role = TextEditingController(text: role),
        org = TextEditingController(text: org);

  factory _ExpRow.fromMap(Map<dynamic, dynamic> map) {
    final period = '${map['period'] ?? ''}';
    final parts = period.contains('—')
        ? period.split('—').map((e) => e.trim()).toList()
        : <String>[period.trim()];
    final start = parts.isNotEmpty ? parts.first : '';
    final end = parts.length > 1 ? parts[1] : '';
    final present = end.isEmpty || end == '至今';
    return _ExpRow(
      start: start,
      end: present ? '' : end,
      present: present,
      role: '${map['role'] ?? ''}',
      org: '${map['org'] ?? ''}',
    );
  }

  final TextEditingController start;
  final TextEditingController end;
  bool present;
  final TextEditingController role;
  final TextEditingController org;

  String get period {
    final s = start.text.trim();
    final e = end.text.trim();
    if (present) return s.isEmpty ? '至今' : '$s — 至今';
    if (e.isEmpty) return s;
    return s.isEmpty ? e : '$s — $e';
  }

  void dispose() {
    start.dispose();
    end.dispose();
    role.dispose();
    org.dispose();
  }
}

class SiteView extends StatefulWidget {
  const SiteView({
    super.key,
    required this.repo,
    required this.onToast,
    required this.onChanged,
  });

  final BlogRepo repo;
  final ValueChanged<String> onToast;
  final VoidCallback onChanged;

  @override
  State<SiteView> createState() => _SiteViewState();
}

class _SiteViewState extends State<SiteView> {
  final List<_SiteField> _siteFields = [];
  final List<_ProjectRow> _projects = [];
  final List<_StackRow> _stack = [];
  final List<_ExpRow> _exps = [];
  Map<String, dynamic> _aboutExtra = <String, dynamic>{};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    try {
      final site = widget.repo.readConfig('site');
      if (site is Map) {
        site.forEach((key, value) {
          _siteFields.add(_SiteField(
            '$key',
            value,
            TextEditingController(text: value?.toString() ?? ''),
          ));
        });
      }

      final projects = widget.repo.readConfig('projects');
      if (projects is List) {
        for (final item in projects) {
          if (item is Map) {
            _projects.add(_ProjectRow(item.map((k, v) => MapEntry('$k', v))));
          }
        }
      }

      final about = widget.repo.readConfig('about');
      if (about is Map) {
        _aboutExtra = about.map((k, v) => MapEntry('$k', v));
        final stack = about['stack'];
        if (stack is List) {
          for (final row in stack) {
            if (row is Map) {
              _stack.add(_StackRow('${row['group'] ?? ''}', '${row['items'] ?? ''}'));
            }
          }
        }
        final experience = about['experience'];
        if (experience is List) {
          for (final row in experience) {
            if (row is Map) _exps.add(_ExpRow.fromMap(row));
          }
        }
      }
      _loaded = true;
    } catch (e) {
      _loaded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onToast('配置读取失败：$e');
      });
    }
  }

  @override
  void dispose() {
    for (final f in _siteFields) {
      f.controller.dispose();
    }
    for (final p in _projects) {
      p.dispose();
    }
    for (final s in _stack) {
      s.dispose();
    }
    for (final e in _exps) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    try {
      final site = <String, dynamic>{};
      for (final field in _siteFields) {
        final text = field.controller.text;
        // 原值不是字符串时，未改动则保留原类型
        site[field.key] = (field.original is String || field.original == null || field.original.toString() != text)
            ? text
            : field.original;
      }
      widget.repo.writeConfig('site', site);

      final projects = _projects
          .map((row) {
            final map = Map<String, dynamic>.from(row.original);
            map['href'] = row.href.text.trim();
            map['showStars'] = row.showStars;
            return map;
          })
          .where((map) => '${map['href']}'.isNotEmpty)
          .toList();
      widget.repo.writeConfig('projects', projects);

      final about = Map<String, dynamic>.from(_aboutExtra);
      about['stack'] = _stack
          .map((row) => {'group': row.group.text.trim(), 'items': row.items.text.trim()})
          .toList();
      about['experience'] = _exps
          .map((row) => {
                'period': row.period,
                'role': row.role.text.trim(),
                'org': row.org.text.trim(),
              })
          .toList();
      widget.repo.writeConfig('about', about);

      widget.onToast('全部已保存');
      widget.onChanged();
    } catch (e) {
      widget.onToast('保存失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 64),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading('\$ cat site.json'),
              ..._siteFields.map(_siteFieldRow),
              _heading('\$ ls ~/projects', divider: true),
              ..._projects.asMap().entries.map((e) => _projectRow(e.key, e.value)),
              const SizedBox(height: 8),
              _addButton('+ 添加项目', () {
                setState(() => _projects.add(_ProjectRow(<String, dynamic>{'href': '', 'name': '', 'description': '', 'meta': ''})));
              }),
              _heading('\$ cat stack.toml', divider: true),
              ..._stack.asMap().entries.map((e) => _stackRow(e.key, e.value)),
              const SizedBox(height: 8),
              _addButton('+ 添加分组', () {
                setState(() => _stack.add(_StackRow('', '')));
              }),
              _heading('\$ cat history.log', divider: true),
              ..._exps.asMap().entries.map((e) => _expRow(e.key, e.value)),
              const SizedBox(height: 8),
              _addButton('+ 添加经历', () {
                setState(() => _exps.add(_ExpRow(start: '', end: '', present: true, role: '', org: '')));
              }),
              const SizedBox(height: 28),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: _saveAll,
                  style: FilledButton.styleFrom(
                    backgroundColor: Tone.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  ),
                  child: Text('保存全部', style: mono(size: 13, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text, {bool divider = false}) {
    return Padding(
      padding: EdgeInsets.only(top: divider ? 32 : 0, bottom: 12),
      child: DecoratedBox(
        decoration: divider
            ? const BoxDecoration(border: Border(top: BorderSide(color: Tone.border)))
            : const BoxDecoration(),
        child: Padding(
          padding: EdgeInsets.only(top: divider ? 24 : 0),
          child: Text(text, style: mono(size: 14, weight: FontWeight.w600, color: Tone.primary)),
        ),
      ),
    );
  }

  Widget _addButton(String label, VoidCallback onTap) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: Tone.border),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(label, style: mono(size: 12, color: Tone.fg)),
        ),
      ),
    );
  }

  Widget _siteFieldRow(_SiteField field) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(field.key, style: mono(size: 11, color: Tone.mutedFg)),
          const SizedBox(height: 4),
          TextField(controller: field.controller, style: mono(size: 13)),
        ],
      ),
    );
  }

  Widget _removeButton(VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text('×', style: mono(size: 15, color: Tone.danger)),
      ),
    );
  }

  Widget _projectRow(int index, _ProjectRow row) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Tone.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: row.href,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: 'https://github.com/user/repo'),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 30,
            child: Row(
              children: [
                Checkbox(
                  value: row.showStars,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) => setState(() => row.showStars = v ?? false),
                ),
                Text('显示 Star', style: mono(size: 11, color: Tone.mutedFg)),
              ],
            ),
          ),
          _removeButton(() {
            setState(() {
              final removed = _projects.removeAt(index);
              removed.dispose();
            });
          }),
        ],
      ),
    );
  }

  Widget _stackRow(int index, _StackRow row) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: TextField(
              controller: row.group,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '分组'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: row.items,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '内容'),
            ),
          ),
          _removeButton(() {
            setState(() {
              final removed = _stack.removeAt(index);
              removed.dispose();
            });
          }),
        ],
      ),
    );
  }

  Widget _expRow(int index, _ExpRow row) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Tone.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: TextField(
              controller: row.start,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '2022-07'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('—', style: mono(size: 12, color: Tone.mutedFg)),
          ),
          SizedBox(
            width: 96,
            child: TextField(
              controller: row.end,
              enabled: !row.present,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '2026-09'),
            ),
          ),
          const SizedBox(width: 10),
          Row(
            children: [
              Checkbox(
                value: row.present,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (v) => setState(() => row.present = v ?? false),
              ),
              Text('至今', style: mono(size: 11, color: Tone.mutedFg)),
            ],
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: row.role,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '职位'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: row.org,
              style: mono(size: 12.5),
              decoration: const InputDecoration(hintText: '公司'),
            ),
          ),
          _removeButton(() {
            setState(() {
              final removed = _exps.removeAt(index);
              removed.dispose();
            });
          }),
        ],
      ),
    );
  }
}
