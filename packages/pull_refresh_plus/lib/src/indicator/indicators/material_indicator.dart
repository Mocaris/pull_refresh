// Adapted to Flutter RefreshIndicator's animation; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/material.dart'
    show Icons, RefreshProgressIndicator, Theme;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'indicator_support.dart';

const _snapDuration = Duration(milliseconds: 150);
const _dismissDuration = Duration(milliseconds: 200);
const _sizeFactorLimit = 1.5;
const _discExtent = 49.0;

/// Floating Material disc: reveal during drag, snap before running, shrink to exit.
mixin MaterialAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;
  Color? get backgroundColor;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  Future<void> onStart(PullRefreshIndicatorState state) async {
    await super.onStart(state);
    if (!state.disableAnimations) await Future<void>.delayed(_snapDuration);
  }

  @override
  Future<void> onEnd(PullRefreshIndicatorState state) async {
    if (!state.disableAnimations) await Future<void>.delayed(_dismissDuration);
    await super.onEnd(state);
  }

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      MaterialIndicatorView(
        state: state,
        direction: direction,
        floating:
            (state.isPulling ? style : processingStyle ?? style) ==
            PullRefreshStyle.fixed,
        extent: extent,
        color: color,
        backgroundColor: backgroundColor,
      );
}

/// Renders the Material disc, progress arc and completion scale.
class MaterialIndicatorView extends StatefulWidget {
  const MaterialIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    this.floating = false,
    this.extent = 89,
    this.color,
    this.backgroundColor,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final bool floating;
  final double extent;
  final Color? color;
  final Color? backgroundColor;

  @override
  State<MaterialIndicatorView> createState() => _MaterialIndicatorViewState();
}

class _MaterialIndicatorViewState extends State<MaterialIndicatorView> {
  bool _resetPosition = false;

  @override
  void didUpdateWidget(MaterialIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new pull resets the completed position; cancelling a drag still animates.
    _resetPosition =
        oldWidget.state.resultIcon != null && widget.state.isPulling;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final direction = widget.direction;
    final floating = widget.floating;
    final extent = widget.extent;
    final color = widget.color;
    final backgroundColor = widget.backgroundColor;
    if (state.isNoMore) {
      return Semantics(
        label: state.label,
        child: Center(child: Icon(Icons.inbox_outlined, color: color)),
      );
    }
    return Semantics(
      label: state.label,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: 0,
          end: state.isPulling
              ? (state.offset / (state.triggerDistance * _sizeFactorLimit))
                    .clamp(0.0, 1.0)
              : 1 / _sizeFactorLimit,
        ),
        duration:
            _resetPosition ||
                state.disableAnimations ||
                state.phase == PullRefreshPhase.drag ||
                state.phase == PullRefreshPhase.armed
            ? Duration.zero
            : indicatorDuration(
                context,
                milliseconds: state.phase == PullRefreshPhase.ready ? 150 : 200,
              ),
        builder: (context, position, _) {
          final foreground = color ?? Theme.of(context).colorScheme.primary;
          final disc = AnimatedScale(
            scale: state.resultIcon != null ? 0 : 1,
            duration: state.isPulling || state.disableAnimations
                ? Duration.zero
                : indicatorDuration(context),
            child: RefreshProgressIndicator(
              value:
                  state.phase == PullRefreshPhase.processing ||
                      state.resultIcon != null
                  ? null
                  : position * .75,
              color: color,
              valueColor: AlwaysStoppedAnimation<Color?>(
                Color.lerp(
                  foreground.withAlpha(0),
                  foreground,
                  (position * _sizeFactorLimit).clamp(0.0, 1.0),
                ),
              ),
              backgroundColor: backgroundColor,
            ),
          );
          if (!floating) return Center(child: disc);
          final vector = state.axisVector * direction;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment(-vector.dx, -vector.dy),
                child: Transform.translate(
                  offset:
                      vector *
                      (math.max(extent, _discExtent) *
                              position *
                              _sizeFactorLimit -
                          _discExtent),
                  child: SizedBox.square(dimension: _discExtent, child: disc),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
