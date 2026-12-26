// Adapted from SmartRefresher WaterDropMaterialHeader; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/material.dart'
    show Colors, RefreshProgressIndicator, Theme;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'indicator_support.dart';
import 'water_drop_material_painters.dart';

/// Shared WaterDropMaterial appearance mixin for header and footer roles.
mixin WaterDropMaterialAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;
  Color? get backgroundColor;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  double layoutExtent(PullRefreshIndicatorState state) => 100;

  @override
  Future<void> onStart(PullRefreshIndicatorState state) async {
    await super.onStart(state);
    await WidgetsBinding.instance.endOfFrame;
    if (!state.disableAnimations) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
    }
  }

  @override
  Future<void> onEnd(PullRefreshIndicatorState state) async {
    if (!state.disableAnimations) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await super.onEnd(state);
  }

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      WaterDropMaterialIndicatorView(
        state: state,
        direction: direction,
        extent: extent,
        foreground: color ?? Colors.white,
        background: backgroundColor ?? Theme.of(context).primaryColor,
      );
}

/// Renders the WaterDropMaterial tether, disc and result.
class WaterDropMaterialIndicatorView extends StatefulWidget {
  const WaterDropMaterialIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    required this.extent,
    required this.foreground,
    required this.background,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final double extent;
  final Color foreground;
  final Color background;

  @override
  State<WaterDropMaterialIndicatorView> createState() =>
      _WaterDropMaterialIndicatorViewState();
}

class _WaterDropMaterialIndicatorViewState
    extends State<WaterDropMaterialIndicatorView>
    with TickerProviderStateMixin {
  late final _bezier = AnimationController(
    vsync: this,
    upperBound: 1.5,
    duration: const Duration(milliseconds: 500),
  );
  late final _position = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _scale = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 300),
  );
  double _value = 0;
  double _lastPull = 0;
  double _lastVisual = 0;
  int _progressGeneration = 0;
  bool _showWater = false;
  PullRefreshPhase? _phase;
  bool get _reduced =>
      widget.state.disableAnimations ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
  double get _rest => (60 / widget.extent).clamp(0.0, 1.0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WaterDropMaterialIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.resultIcon != null && widget.state.isPulling) {
      _lastPull = 0;
      _lastVisual = widget.state.visualOffset;
      // Reset the native arc for a new pull, preserving ready/processing continuity.
      _progressGeneration++;
    }
    _sync();
  }

  void _sync() {
    final state = widget.state;
    final changed = _phase != state.phase;
    final wasFinishing =
        _phase == PullRefreshPhase.result ||
        _phase == PullRefreshPhase.ending ||
        _phase == PullRefreshPhase.retracting;
    _phase = state.phase;
    if (state.isPulling) {
      _showWater = false;
      _bezier.stop();
      _position.stop();
      _scale.stop();
      if (state.phase == PullRefreshPhase.drag ||
          state.phase == PullRefreshPhase.armed) {
        _lastPull = state.offset;
        _lastVisual = state.visualOffset;
      }
      final returning =
          state.phase == PullRefreshPhase.idle ||
          state.phase == PullRefreshPhase.retracting;
      final distance = returning && _lastVisual > 0
          ? _lastPull * (state.visualOffset / _lastVisual).clamp(0.0, 1.0)
          : state.offset;
      final offset = math.min(80.0, distance);
      _value = (offset / state.triggerDistance).clamp(0.0, 1.5);
      _bezier.value = _value;
      _position.value = _value * .3;
      _scale.value = offset < 40 ? 0 : (_value * 2 - .5).clamp(0.0, 1.0);
    } else if (state.phase == PullRefreshPhase.ready && changed) {
      _showWater = !_reduced;
      _bezier.value = 1.01;
      if (!_reduced) {
        _bezier.animateTo(
          1.5,
          curve: Curves.bounceOut,
          duration: const Duration(milliseconds: 550),
        );
        _position
            .animateTo(
              _rest,
              curve: Curves.bounceOut,
              duration: const Duration(milliseconds: 550),
            )
            .orCancel
            .then((_) {
              if (mounted) setState(() => _showWater = false);
            })
            .onError<TickerCanceled>((_, _) {});
      }
    } else if (state.phase == PullRefreshPhase.processing && changed) {
      _position.value = _rest;
      _bezier.value = 1.5;
      _scale.value = 1;
      _showWater = false;
    } else if (state.isFinishing && !wasFinishing) {
      _showWater = false;
      _bezier.stop();
      _position.stop();
      if (!_reduced) _scale.animateTo(0);
    }
    if (_reduced) {
      _bezier.stop();
      _position.stop();
      _scale.stop();
      if (!state.isPulling) {
        _showWater = false;
        _bezier.value = 1.5;
        _position.value = _rest;
        _scale.value = state.resultIcon != null ? 0 : 1;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final vector = state.axisVector * widget.direction;
    return Semantics(
      label: state.label,
      child: AnimatedBuilder(
        animation: Listenable.merge([_bezier, _position, _scale]),
        builder: (context, _) {
          final slide = -.5 + 2 * _position.value;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: WaterMaterialBezierPainter(
                    value: _bezier.value,
                    color: widget.background,
                    axis: state.axis,
                    direction: vector.dx + vector.dy,
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _showWater
                      ? WaterMaterialTetherPainter(
                          slide: slide,
                          ratio: _rest,
                          color: widget.background,
                          axis: state.axis,
                          direction: vector.dx + vector.dy,
                        )
                      : null,
                  child: Transform.translate(
                    offset: vector * (slide * 100),
                    child: ScaleTransition(
                      scale: _scale,
                      child: Align(
                        alignment: Alignment(-vector.dx, -vector.dy),
                        child: TickerMode(
                          enabled: !_reduced,
                          child: RefreshProgressIndicator(
                            key: ValueKey(_progressGeneration),
                            value: state.isPulling ? _value : null,
                            valueColor: AlwaysStoppedAnimation<Color?>(
                              Color.lerp(
                                widget.foreground.withAlpha(0),
                                widget.foreground,
                                (_position.value * 1.5).clamp(0.0, 1.0),
                              ),
                            ),
                            backgroundColor: widget.background,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _bezier.dispose();
    _position.dispose();
    _scale.dispose();
    super.dispose();
  }
}
