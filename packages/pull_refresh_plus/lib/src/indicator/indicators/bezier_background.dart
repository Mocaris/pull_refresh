// Adapted from EasyRefresh BezierBackground; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/physics.dart';

import '../indicator.dart';
import 'indicator_support.dart';

SpringDescription bezierSpring(double offset, double trigger, double velocity) {
  final mass = 1 + (offset - trigger).clamp(0.0, 100.0) / 100;
  final ratio = velocity.abs() > 2000
      ? (.30 + (velocity.abs() - 2000) / 10000 * .18).clamp(.30, .58)
      : .30;
  return SpringDescription.withDampingRatio(
    mass: mass,
    stiffness: 280,
    ratio: ratio,
  );
}

/// Animated Bezier wave and disappearance background.
class BezierBackground extends StatefulWidget {
  const BezierBackground({
    super.key,
    required this.state,
    required this.direction,
    required this.color,
    required this.triggerOffset,
    this.disappearDuration,
    this.onReboundChanged,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final Color color;
  final double triggerOffset;
  final Duration? disappearDuration;
  final ValueChanged<double>? onReboundChanged;

  @override
  State<BezierBackground> createState() => _BezierBackgroundState();
}

class _BezierBackgroundState extends State<BezierBackground>
    with TickerProviderStateMixin {
  late final AnimationController _rebound = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => widget.onReboundChanged?.call(_rebound.value));
  late final _disappear = AnimationController(
    vsync: this,
    duration: widget.disappearDuration ?? Duration.zero,
  );
  bool get _reduced =>
      widget.state.disableAnimations ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(null);
  }

  @override
  void didUpdateWidget(BezierBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _disappear.duration = widget.disappearDuration ?? Duration.zero;
    _sync(oldWidget.state);
  }

  void _sync(PullRefreshIndicatorState? previous) {
    final state = widget.state;
    if (state.isPulling) {
      _rebound.stop();
      _disappear.value = 0;
    } else if (state.phase == PullRefreshPhase.ready &&
        previous?.phase != state.phase) {
      final start = state.visualOffset;
      final target = widget.triggerOffset;
      if (_reduced) {
        _rebound.value = target;
      } else {
        _rebound.animateWith(
          SpringSimulation(
            bezierSpring(start, target, state.velocity),
            start,
            target,
            state.velocity,
            tolerance: const Tolerance(distance: .001, velocity: .001),
          ),
        );
      }
    }
    if (state.isFinishing &&
        previous?.isFinishing != true &&
        widget.disappearDuration != null) {
      if (_reduced) {
        _disappear.value = 1;
      } else {
        _disappear.forward(from: 0);
      }
    }
    if (_reduced) _rebound.stop();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_rebound, _disappear]),
    builder: (context, _) {
      final vector = widget.state.axisVector * widget.direction;
      final offset = math.max(
        widget.state.visualOffset,
        _rebound.isAnimating ? _rebound.value : 0.0,
      );
      return OverflowBox(
        alignment: Alignment(-vector.dx, -vector.dy),
        minHeight: widget.state.axis == Axis.vertical ? offset : null,
        maxHeight: widget.state.axis == Axis.vertical ? offset : null,
        minWidth: widget.state.axis == Axis.horizontal ? offset : null,
        maxWidth: widget.state.axis == Axis.horizontal ? offset : null,
        child: ClipPath(
          clipper:
              widget.disappearDuration != null &&
                  widget.state.resultIcon != null
              ? BezierDisappearClipper(scale: _disappear.value)
              : BezierWaveClipper(
                  axis: widget.state.axis,
                  reverse: vector.dx + vector.dy < 0,
                  actualTriggerOffset: widget.triggerOffset,
                  reboundOffset: _rebound.isAnimating ? _rebound.value : null,
                ),
          child: ColoredBox(
            color: widget.color,
            child: const SizedBox.expand(),
          ),
        ),
      );
    },
  );

  @override
  void dispose() {
    _rebound.dispose();
    _disappear.dispose();
    super.dispose();
  }
}

/// Original offset-based geometry, independent of the finger's raw progress.
class BezierWaveClipper extends CustomClipper<Path> {
  const BezierWaveClipper({
    required this.axis,
    required this.reverse,
    required this.actualTriggerOffset,
    this.reboundOffset,
  });
  final Axis axis;
  final bool reverse;
  final double actualTriggerOffset;
  final double? reboundOffset;

  @override
  Path getClip(Size size) {
    final width = size.width;
    final height = size.height;
    final path = Path();
    if (axis == Axis.vertical) {
      if (reverse) {
        final start = reboundOffset == null
            ? math.max(0.0, height - actualTriggerOffset)
            : height - actualTriggerOffset;
        path.moveTo(width, start);
        path.lineTo(width, height);
        path.lineTo(0, height);
        path.lineTo(0, start);
        if (reboundOffset != null) {
          path.quadraticBezierTo(
            width / 2,
            start - (reboundOffset! - actualTriggerOffset) * 2,
            width,
            start,
          );
        } else if (height <= actualTriggerOffset) {
          path.lineTo(width, start);
        } else {
          path.quadraticBezierTo(
            width / 2,
            -(height - actualTriggerOffset),
            width,
            start,
          );
        }
      } else {
        final start = reboundOffset == null
            ? math.min(height, actualTriggerOffset)
            : actualTriggerOffset;
        path.moveTo(width, start);
        path.lineTo(width, 0);
        path.lineTo(0, 0);
        path.lineTo(0, start);
        if (reboundOffset != null) {
          path.quadraticBezierTo(
            width / 2,
            (reboundOffset! - actualTriggerOffset) * 2 + actualTriggerOffset,
            width,
            start,
          );
        } else if (height <= actualTriggerOffset) {
          path.lineTo(width, start);
        } else {
          path.quadraticBezierTo(
            width / 2,
            height * 2 - actualTriggerOffset,
            width,
            start,
          );
        }
      }
    } else {
      if (reverse) {
        final start = math.max(0.0, width - actualTriggerOffset);
        path.moveTo(start, 0);
        path.lineTo(width, 0);
        path.lineTo(width, height);
        path.lineTo(start, height);
        if (reboundOffset != null) {
          path.quadraticBezierTo(
            start - (reboundOffset! - actualTriggerOffset) * 2,
            height / 2,
            start,
            0,
          );
        } else if (width <= actualTriggerOffset) {
          path.lineTo(start, 0);
        } else {
          path.quadraticBezierTo(
            -(width - actualTriggerOffset),
            height / 2,
            start,
            0,
          );
        }
      } else {
        final start = math.min(width, actualTriggerOffset);
        path.moveTo(start, 0);
        path.lineTo(0, 0);
        path.lineTo(0, height);
        path.lineTo(start, height);
        if (reboundOffset != null) {
          path.quadraticBezierTo(
            (reboundOffset! - actualTriggerOffset) * 2 + actualTriggerOffset,
            height / 2,
            start,
            0,
          );
        } else if (width <= actualTriggerOffset) {
          path.lineTo(start, 0);
        } else {
          path.quadraticBezierTo(
            width * 2 - actualTriggerOffset,
            height / 2,
            start,
            0,
          );
        }
      }
    }
    return path..close();
  }

  @override
  bool shouldReclip(BezierWaveClipper oldClipper) =>
      axis != oldClipper.axis ||
      reverse != oldClipper.reverse ||
      actualTriggerOffset != oldClipper.actualTriggerOffset ||
      reboundOffset != oldClipper.reboundOffset;
}

/// Clips the Bezier background as its result animation expands.
class BezierDisappearClipper extends CustomClipper<Path> {
  const BezierDisappearClipper({required this.scale});
  final double scale;

  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    Path()..addOval(
      Rect.fromCircle(
        center: Offset(size.width / 2, size.height / 2),
        radius: (size.width + size.height) / 2 * scale,
      ),
    ),
  );
  @override
  bool shouldReclip(BezierDisappearClipper oldClipper) =>
      scale != oldClipper.scale;
}
