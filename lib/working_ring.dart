import 'package:flutter/material.dart';

/// The working mark: a small ring that sweeps for as long as the program is
/// at work. Kept to the glyph's own footprint so the bar does not move when a
/// pane goes from working to done.
class WorkingRing extends StatelessWidget {
  const WorkingRing({
    super.key,
    required this.color,
    required this.semanticsLabel,
  });

  /// The ring's side, in logical pixels.
  static const size = 11.0;

  static const _stroke = 1.6;

  final Color color;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    // The boundary keeps the sweep from repainting the rest of the bar.
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: CircularProgressIndicator(
          strokeWidth: _stroke,
          color: color,
          semanticsLabel: semanticsLabel,
        ),
      ),
    );
  }
}
