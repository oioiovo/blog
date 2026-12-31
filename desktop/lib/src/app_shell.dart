import 'package:flutter/material.dart';

import 'posts_view.dart';
import 'repo.dart';
import 'site_view.dart';
import 'ui.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.repo});

  final BlogRepo repo;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  int _changed = 0;
  bool _publishing = false;

  @override
  void initState() {
    super.initState();
    _refreshGit();
  }

  Future<void> _refreshGit() async {
    final changed = await widget.repo.trackedChanges();
    if (!mounted) return;
    setState(() => _changed = changed.length);
  }

  void _toast(String message) {
    if (!mounted) return;
    showToast(context, message);
  }

  Future<void> _publish() async {
    if (_publishing) return;
    setState(() => _publishing = true);
    final result = await widget.repo.publish();
    if (!mounted) return;
    setState(() => _publishing = false);
    _toast(result.ok ? result.message : '发布失败：${result.message}');
    await _refreshGit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                PostsView(
                  repo: widget.repo,
                  onToast: _toast,
                  onChanged: _refreshGit,
                ),
                SiteView(
                  repo: widget.repo,
                  onToast: _toast,
                  onChanged: _refreshGit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      decoration: const BoxDecoration(
        color: Tone.card,
        border: Border(bottom: BorderSide(color: Tone.border)),
      ),
      child: Row(
        children: [
          Tooltip(
            message: widget.repo.root,
            waitDuration: const Duration(milliseconds: 300),
            child: Text('~/blog-admin', style: mono(size: 13, weight: FontWeight.w600)),
          ),
          const SizedBox(width: 22),
          _tabButton('文章', 0),
          const SizedBox(width: 4),
          _tabButton('站点配置', 1),
          const Spacer(),
          Text(
            _changed > 0 ? '$_changed 个文件待发布' : '已是最新',
            style: mono(size: 11, color: _changed > 0 ? Tone.primary : Tone.mutedFg),
          ),
          const SizedBox(width: 14),
          FilledButton(
            onPressed: _publishing ? null : _publish,
            style: FilledButton.styleFrom(
              backgroundColor: _changed > 0 ? Tone.primary : Tone.mutedFg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              minimumSize: Size.zero,
            ),
            child: Text(
              _publishing ? '发布中...' : '发布',
              style: mono(size: 13, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final active = _tab == index;
    return InkWell(
      onTap: () => setState(() => _tab = index),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Tone.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: mono(
            size: 12.5,
            color: active ? Colors.white : Tone.fg,
            weight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
