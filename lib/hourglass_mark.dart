import 'dart:async';

import 'package:flutter/material.dart';

import 'program_status.dart';

/// The working mark as a real hourglass: it rests while the sand runs, then
/// is turned over. Frames are drawn only during the turn, so a long task
/// does not keep the window repainting.
class HourglassMark extends StatefulWidget {
  const HourglassMark({
    super.key,
    required this.style,
    required this.semanticsLabel,
  });

  /// How long the glass stands before it is turned.
  static const rest = Duration(milliseconds: 1600);

  /// How long one turn takes.
  static const flip = Duration(milliseconds: 500);

  /// The sand run out: turned over, it is a full glass again.
  static const _runOut = '⌛';

  final TextStyle style;
  final String semanticsLabel;

  @override
  State<HourglassMark> createState() => _HourglassMarkState();
}

class _HourglassMarkState extends State<HourglassMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HourglassMark.flip,
  )..addStatusListener(_onStatus);
  late final Animation<double> _turns = Tween<double>(
    begin: 0,
    end: 0.5,
  ).chain(CurveTween(curve: Curves.easeInOut)).animate(_controller);
  Timer? _resting;

  @override
  void initState() {
    super.initState();
    _stand();
  }

  @override
  void dispose() {
    _resting?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _stand() {
    _resting = Timer(HourglassMark.rest, _controller.forward);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _controller.reset();
    _stand();
  }

  @override
  Widget build(BuildContext context) {
    // The boundary keeps a turn from repainting the rest of the bar.
    return RepaintBoundary(
      child: RotationTransition(turns: _turns, child: _glass()),
    );
  }

  Widget _glass() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Text(
        _controller.isAnimating
            ? HourglassMark._runOut
            : statusMark(ProgramState.working),
        semanticsLabel: widget.semanticsLabel,
        style: widget.style,
      ),
    );
  }
}
