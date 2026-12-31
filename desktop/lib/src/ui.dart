import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

/// 与旧网页后台一致的配色（由 oklch 近似换算）
class Tone {
  const Tone._();

  static const bg = Color(0xFFF6F7F9);
  static const fg = Color(0xFF23262E);
  static const card = Color(0xFFFCFCFD);
  static const primary = Color(0xFF3B5BC9);
  static const muted = Color(0xFFEDEFF3);
  static const mutedFg = Color(0xFF6E7383);
  static const border = Color(0xFFE2E5EB);
  static const accent = Color(0xFFE9CA8C);
  static const danger = Color(0xFFBF3B2E);
  static const hover = Color(0xFFF0F2F6);
}

/// 等宽字体按平台选择，避免依赖额外字体资源
final String monoFont = Platform.isWindows
    ? 'Consolas'
    : Platform.isMacOS
        ? 'Menlo'
        : 'DejaVu Sans Mono';

TextStyle mono({
  double size = 13,
  Color color = Tone.fg,
  FontWeight weight = FontWeight.w400,
  double? height,
}) =>
    TextStyle(
      fontFamily: monoFont,
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
    );

TextStyle sans({
  double size = 14,
  Color color = Tone.fg,
  FontWeight weight = FontWeight.w400,
  double? height,
}) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight, height: height);

OutlineInputBorder _outline(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: color),
    );

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Tone.primary).copyWith(
    primary: Tone.primary,
    surface: Tone.card,
    onSurface: Tone.fg,
    error: Tone.danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Tone.bg,
    dividerColor: Tone.border,
    dividerTheme: const DividerThemeData(color: Tone.border, thickness: 1, space: 1),
    splashFactory: NoSplash.splashFactory,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Tone.primary,
      selectionColor: Color(0x333B5BC9),
      selectionHandleColor: Tone.primary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      hintStyle: sans(size: 12, color: Tone.mutedFg),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      border: _outline(Tone.border),
      enabledBorder: _outline(Tone.border),
      focusedBorder: _outline(Tone.primary),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Tone.border),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Tone.primary,
      contentTextStyle: mono(size: 13, color: Colors.white),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Tone.primary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

MarkdownStyleSheet markdownSheet() => MarkdownStyleSheet(
      p: sans(size: 14, height: 1.75),
      a: const TextStyle(color: Tone.primary),
      em: const TextStyle(fontStyle: FontStyle.italic),
      strong: const TextStyle(fontWeight: FontWeight.w600),
      h1: sans(size: 21, weight: FontWeight.w700, height: 1.4),
      h2: sans(size: 17.5, weight: FontWeight.w700),
      h3: sans(size: 15.5, weight: FontWeight.w600),
      h4: sans(size: 14.5, weight: FontWeight.w600),
      code: mono(size: 12.5, color: Tone.fg).copyWith(backgroundColor: Tone.muted),
      codeblockDecoration: BoxDecoration(
        color: Tone.muted,
        borderRadius: BorderRadius.circular(8),
      ),
      codeblockPadding: const EdgeInsets.all(14),
      blockquote: sans(size: 14, color: Tone.mutedFg, height: 1.7),
      blockquotePadding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      blockquoteDecoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Tone.border, width: 3)),
      ),
      listBullet: sans(size: 14),
      listIndent: 22,
      blockSpacing: 10,
      h2Padding: const EdgeInsets.only(bottom: 6),
      tableHead: sans(size: 13, weight: FontWeight.w600),
      tableBody: sans(size: 13),
      tableBorder: TableBorder.all(color: Tone.border),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      horizontalRuleDecoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Tone.border)),
      ),
    );

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1800),
        width: 360,
      ),
    );
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
}) {
  final controller = TextEditingController(text: initial);
  controller.selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: mono(size: 14, weight: FontWeight.w600)),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      content: SizedBox(
        width: 380,
        child: TextField(
          controller: controller,
          autofocus: true,
          style: mono(size: 13),
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('确定'),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(BuildContext context, String message) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(message, style: sans(size: 14, height: 1.6)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: EdgeInsets.zero,
      content: const SizedBox.shrink(),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Tone.danger),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// 目录树的一行：hover 高亮 + 左内边距缩进
class TreeRow extends StatefulWidget {
  const TreeRow({
    super.key,
    required this.depth,
    required this.child,
    this.active = false,
    this.onTap,
    this.onSecondaryTapDown,
  });

  final int depth;
  final Widget child;
  final bool active;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  State<TreeRow> createState() => _TreeRowState();
}

class _TreeRowState extends State<TreeRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onSecondaryTapDown: widget.onSecondaryTapDown,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: EdgeInsets.only(left: 6 + widget.depth * 14, right: 6, top: 5, bottom: 5),
          decoration: BoxDecoration(
            color: widget.active
                ? Tone.accent.withValues(alpha: 0.55)
                : _hover
                    ? Tone.hover
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
