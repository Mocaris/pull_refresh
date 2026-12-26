// Adapted from EasyRefresh BezierCircleIndicator; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/material.dart'
    show CircularProgressIndicator, Colors, Theme;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'bezier_background.dart';
import 'bezier_circle_painters.dart';
import 'indicator_support.dart';

const _ballRadius = 16.0;
const _progressRadius = 20.0;

/// Shared BezierCircle appearance mixin for header and footer roles.
mixin BezierCircleAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;
  Color? get backgroundColor;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  double layoutExtent(PullRefreshIndicatorState state) =>
      math.max(0.0, state.visualOffset);

  @override
  Future<void> onEnd(PullRefreshIndicatorState state) async {
    if (!state.disableAnimations) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    await super.onEnd(state);
  }

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      BezierCircleIndicatorView(
        state: state,
        direction: direction,
        triggerOffset: extent,
        foreground: color ?? Colors.white,
        background: backgroundColor ?? Theme.of(context).primaryColor,
      );
}

/// Renders the BezierCircle spheres, ring and completion drop.
class BezierCircleIndicatorView extends StatefulWidget {
  const BezierCircleIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    required this.triggerOffset,
    required this.foreground,
    required this.background,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final double triggerOffset;
  final Color foreground;
  final Color background;

  @override
  State<BezierCircleIndicatorView> createState() =>
      _BezierCircleIndicatorViewState();
}

class _BezierCircleIndicatorViewState extends State<BezierCircleIndicatorView>
    with TickerProviderStateMixin {
  late final _entry = AnimationController.unbounded(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _end = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  double _rebound = 0;
  bool get _reduced =>
      widget.state.disableAnimations ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
  double get _centerTop => widget.triggerOffset / 2 - _ballRadius;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(null);
  }

  @override
  void didUpdateWidget(BezierCircleIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(oldWidget.state);
  }

  void _sync(PullRefreshIndicatorState? previous) {
    final state = widget.state;
    if (state.phase == PullRefreshPhase.processing &&
        previous?.phase != state.phase) {
      _entry.value = _ballRadius * 2 + state.visualOffset;
      if (_reduced) {
        _entry.value = _centerTop;
      } else {
        _entry.animateTo(_centerTop);
      }
    } else if (state.phase != PullRefreshPhase.processing) {
      _entry.stop();
    }
    if (state.isFinishing && previous?.isFinishing != true) {
      if (_reduced) {
        _end.value = 1;
      } else {
        _end.forward(from: 0);
      }
    } else if (state.isPulling) {
      _end.reset();
    }
    if (_reduced) {
      _entry.stop();
      _end.stop();
    }
  }

  // One clock keeps the original 500ms ring + 300ms drop continuous.
  double get _ringProgress => (_end.value * 8 / 5).clamp(0.0, 1.0);
  double get _dropTop =>
      _centerTop +
      (widget.triggerOffset + _ballRadius * 2 - _centerTop) *
          ((_end.value * 800 - 500) / 300).clamp(0.0, 1.0);

  Widget _paint(CustomPainter painter) =>
      Positioned.fill(child: CustomPaint(painter: painter));

  Widget _progress(double radius, double? value, double opacity) {
    final vector = widget.state.axisVector * widget.direction;
    final position = widget.triggerOffset / 2 - radius;
    return Positioned(
      top: widget.state.axis == Axis.vertical && vector.dy > 0
          ? position
          : null,
      bottom: widget.state.axis == Axis.vertical && vector.dy < 0
          ? position
          : null,
      left: widget.state.axis == Axis.horizontal && vector.dx > 0
          ? position
          : null,
      right: widget.state.axis == Axis.horizontal && vector.dx < 0
          ? position
          : null,
      child: SizedBox.square(
        dimension: radius * 2,
        child: Opacity(
          opacity: opacity,
          child: TickerMode(
            enabled: !_reduced,
            child: CircularProgressIndicator(
              color: widget.foreground,
              strokeWidth: 2,
              value: value,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final vector = state.axisVector * widget.direction;
    final paintDirection = vector.dx + vector.dy;
    return Semantics(
      label: state.label,
      child: Align(
        alignment: Alignment(-vector.dx, -vector.dy),
        child: SizedBox(
          height: state.axis == Axis.vertical
              ? math.max(0.0, state.visualOffset)
              : null,
          width: state.axis == Axis.horizontal
              ? math.max(0.0, state.visualOffset)
              : null,
          child: AnimatedBuilder(
            animation: Listenable.merge([_entry, _end]),
            builder: (context, _) => Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: BezierBackground(
                    state: state,
                    direction: widget.direction,
                    color: widget.background,
                    triggerOffset: widget.triggerOffset,
                    onReboundChanged: (value) => _rebound = value,
                  ),
                ),
                if (state.phase == PullRefreshPhase.processing) ...[
                  _paint(
                    BezierBallPainter(
                      color: widget.foreground,
                      ballCenterY: _entry.value + _ballRadius,
                      reboundOffset: _entry.isAnimating ? _rebound : null,
                      axis: state.axis,
                      direction: paintDirection,
                    ),
                  ),
                  if (!_entry.isAnimating) _progress(_progressRadius, null, 1),
                  if (_entry.isAnimating && _entry.value >= _ballRadius)
                    _paint(
                      BezierBallTailPainter(
                        color: widget.foreground,
                        ballCenterY: _entry.value + _ballRadius,
                        scale:
                            (widget.triggerOffset - _entry.value) /
                            (widget.triggerOffset / 2 + _ballRadius),
                        reboundOffset: _rebound,
                        axis: state.axis,
                        direction: paintDirection,
                      ),
                    ),
                ],
                if (state.resultIcon != null) ...[
                  if (_end.isAnimating)
                    _paint(
                      BezierBallPainter(
                        color: widget.foreground,
                        ballCenterY: _dropTop + _ballRadius,
                        axis: state.axis,
                        direction: paintDirection,
                      ),
                    ),
                  if (_end.isAnimating && _end.value < 5 / 8)
                    _progress(
                      _progressRadius + _ringProgress * 4,
                      1,
                      1 - _ringProgress,
                    ),
                  if (_end.isAnimating && _end.value >= 5 / 8)
                    _paint(
                      BezierBallDropPainter(
                        color: widget.foreground,
                        ballCenterY: _dropTop + _ballRadius,
                        axis: state.axis,
                        direction: paintDirection,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _entry.dispose();
    _end.dispose();
    super.dispose();
  }
}
