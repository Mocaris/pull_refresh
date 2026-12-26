import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../indicator.dart';

/// Convenience phase, result and rotation helpers for appearances.
/// Indicator phase, motion and result helpers shared by built-in appearances.
extension IndicatorPhase on PullRefreshIndicatorState {
  /// Arrow rotation that points away from the current edge.
  double get axisRotation => switch (axisDirection) {
    AxisDirection.down => 0,
    AxisDirection.up => math.pi,
    AxisDirection.right => -math.pi / 2,
    AxisDirection.left => math.pi / 2,
  };

  /// True during pre-task phases and retraction without a task result.
  bool get isPulling =>
      !isNoMore &&
      (phase == PullRefreshPhase.idle ||
          phase == PullRefreshPhase.drag ||
          phase == PullRefreshPhase.armed ||
          (phase == PullRefreshPhase.retracting &&
              result == PullRefreshResult.none));

  /// True while the onStart hook or task callback is running.
  bool get isRunning =>
      phase == PullRefreshPhase.ready || phase == PullRefreshPhase.processing;

  /// True while a task result is displayed or its end hook runs.
  bool get isFinishing =>
      phase == PullRefreshPhase.result ||
      phase == PullRefreshPhase.ending ||
      (phase == PullRefreshPhase.retracting &&
          result != PullRefreshResult.none);

  /// True when the footer is locked with no more data (and not failed).
  bool get isNoMore => noMore && result != PullRefreshResult.failure;

  /// Result icon matching the current outcome, or null while pulling/running.
  IconData? get resultIcon => isNoMore
      ? Icons.done_all
      : switch (result) {
          PullRefreshResult.success => Icons.check_circle_outline,
          PullRefreshResult.failure => Icons.error_outline,
          PullRefreshResult.noMore => Icons.done_all,
          _ => null,
        };
}

/// Resolves a duration respecting the platform's reduced-motion setting.
Duration indicatorDuration(BuildContext context, {int milliseconds = 200}) =>
    MediaQuery.maybeOf(context)?.disableAnimations == true
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// Icon and localized status text shown for task results.
class TextIndicatorResult extends StatelessWidget {
  const TextIndicatorResult({super.key, required this.state, this.color});
  final PullRefreshIndicatorState state;
  final Color? color;

  @override
  Widget build(BuildContext context) => Center(
    child: Flex(
      direction: state.axis == Axis.horizontal
          ? Axis.vertical
          : Axis.horizontal,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(state.resultIcon, size: 22, color: color),
        SizedBox(
          width: state.axis == Axis.vertical ? 8 : 0,
          height: state.axis == Axis.horizontal ? 8 : 0,
        ),
        Flexible(
          child: Text(
            state.label,
            textAlign: TextAlign.center,
            style: TextStyle(color: color),
          ),
        ),
      ],
    ),
  );
}

/// Orient geometry without rotating text or Flutter's progress widgets.
Size orientIndicatorCanvas(
  Canvas canvas,
  Size size,
  Axis axis,
  double direction,
) {
  canvas.save();
  if (axis == Axis.horizontal) {
    canvas.translate(0, size.height);
    canvas.rotate(-math.pi / 2);
    size = Size(size.height, size.width);
  }
  if (direction < 0) {
    canvas.translate(0, size.height);
    canvas.scale(1, -1);
  }
  return size;
}
