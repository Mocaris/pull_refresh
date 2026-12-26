// Adapted from EasyRefresh BezierIndicator; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors, Icons, Theme;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'bezier_background.dart';
import 'bezier_hour_glass.dart';
import 'indicator_support.dart';

/// Shared Bezier appearance mixin for header and footer roles.
mixin BezierAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;
  Color? get backgroundColor;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  double layoutExtent(PullRefreshIndicatorState state) =>
      math.max(0.0, state.visualOffset);

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      BezierIndicatorView(
        state: state,
        direction: direction,
        triggerOffset: extent,
        foreground: color ?? Colors.white,
        background: backgroundColor ?? Theme.of(context).primaryColor,
        disappearDuration: completeDuration,
      );
}

/// Renders Bezier balls, background and hourglass for one edge.
class BezierIndicatorView extends StatefulWidget {
  const BezierIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    required this.triggerOffset,
    required this.foreground,
    required this.background,
    required this.disappearDuration,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final double triggerOffset;
  final Color foreground;
  final Color background;
  final Duration disappearDuration;

  @override
  State<BezierIndicatorView> createState() => _BezierIndicatorViewState();
}

class _BezierIndicatorViewState extends State<BezierIndicatorView>
    with SingleTickerProviderStateMixin {
  late final _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  bool get _reduced =>
      widget.state.disableAnimations ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BezierIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.phase != widget.state.phase || _reduced) _sync();
  }

  void _sync() {
    if (widget.state.isRunning) {
      if (_reduced) {
        _entry.value = 1;
      } else if (!_entry.isAnimating) {
        _entry.forward(from: 0);
      }
    } else {
      _entry.stop();
      if (widget.state.isPulling) _entry.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final offset = math.max(0.0, state.visualOffset);
    final vector = state.axisVector * widget.direction;
    return Semantics(
      label: state.label,
      child: Align(
        alignment: Alignment(-vector.dx, -vector.dy),
        child: SizedBox(
          height: state.axis == Axis.vertical ? offset : null,
          width: state.axis == Axis.horizontal ? offset : null,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: BezierBackground(
                  state: state,
                  direction: widget.direction,
                  color: widget.background,
                  triggerOffset: widget.triggerOffset,
                  disappearDuration: widget.disappearDuration,
                ),
              ),
              if (offset > 0 && !state.isNoMore)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final ballSize = math.min(12.0, offset);
                      final scale = offset / widget.triggerOffset;
                      final length = state.axis == Axis.vertical
                          ? constraints.maxWidth
                          : constraints.maxHeight;
                      final area = math.min(400.0, length);
                      return AnimatedBuilder(
                        animation: _entry,
                        builder: (context, _) => Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var i = 0; i < 7; i++)
                              Positioned(
                                left: state.axis == Axis.vertical
                                    ? (length - ballSize) / 2 +
                                          area / 8 * scale * (i - 3)
                                    : null,
                                bottom: state.axis == Axis.horizontal
                                    ? (length - ballSize) / 2 +
                                          area / 8 * scale * (i - 3)
                                    : null,
                                child: Opacity(
                                  opacity:
                                      (1 - .8 / 3 * (i - 3).abs()) *
                                      math.min(1.0, scale) *
                                      (state.isPulling
                                          ? 1
                                          : _entry.isAnimating
                                          ? 1 - _entry.value
                                          : 0),
                                  child: SizedBox.square(
                                    dimension: ballSize,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: widget.foreground,
                                        borderRadius: BorderRadius.circular(
                                          ballSize / 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              if (state.isRunning)
                AnimatedBuilder(
                  animation: _entry,
                  builder: (context, child) =>
                      Transform.scale(scale: _entry.value, child: child),
                  child: BezierHourGlass(
                    color: widget.foreground,
                    disableAnimations: _reduced,
                  ),
                ),
              if (state.isNoMore)
                Center(
                  child: Icon(
                    Icons.inbox_outlined,
                    color: widget.foreground,
                    size: 32,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }
}
