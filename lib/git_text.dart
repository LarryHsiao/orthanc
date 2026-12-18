import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'tool_pane.dart';

/// The Git pane's few styles, drawn from the terminal's own colours.
class GitText {
  const GitText(this.theme);

  static const _mono = 'Menlo';
  static const _monoFallback = ['Consolas', 'Liberation Mono'];

  final TerminalTheme theme;

  TextStyle get plain =>
      TextStyle(fontSize: ToolPane.fontSize, color: theme.foreground);

  TextStyle get strong => plain.copyWith(fontWeight: FontWeight.w700);

  TextStyle get dim => plain.copyWith(color: theme.brightBlack);

  /// For paths, counts and commit ids, whose digits should line up.
  TextStyle code(Color color) => plain.copyWith(
    color: color,
    fontSize: ToolPane.fontSize - 1,
    fontFamily: _mono,
    fontFamilyFallback: _monoFallback,
  );
}

/// A path on one line that gives up its folders before its last part, which
/// is the part that tells it from its neighbours. Hovering shows it whole.
class GitPathText extends StatelessWidget {
  const GitPathText(
    this.path, {
    super.key,
    required this.folderStyle,
    required this.nameStyle,
  });

  final String path;
  final TextStyle folderStyle;
  final TextStyle nameStyle;

  @override
  Widget build(BuildContext context) {
    final cut = path.lastIndexOf(RegExp(r'[\\/]')) + 1;
    return Tooltip(
      message: path,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Flexible(child: _line(path.substring(0, cut), folderStyle)),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth),
              child: _line(path.substring(cut), nameStyle),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _line(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}
