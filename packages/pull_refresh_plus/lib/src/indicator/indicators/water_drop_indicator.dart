// Adapted from SmartRefresher WaterDropHeader; see THIRD_PARTY_NOTICES.md.
import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    show CircularProgressIndicator, Colors, Icons;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'indicator_support.dart';
import 'water_drop_painter.dart';

const _waterDropDuration = Duration(milliseconds: 400);

double waterDropStretch(double offset) => (offset - 44).clamp(0.0, 50.0);

// animateTo scales its default duration by the remaining controller range.
Duration waterDropContractDuration(double offset) =>
    _waterDropDuration * (waterDropStretch(offset) / 50);

/// Shared WaterDrop appearance mixin for header and footer roles.
mixin WaterDropAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;
  Color? get backgroundColor;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  Future<void> onStart(PullRefreshIndicatorState state) async {
    await super.onStart(state);
    await WidgetsBinding.instance.endOfFrame;
    if (!state.disableAnimations) {
      await Future<void>.delayed(
        waterDropContractDuration(state.releaseOffset),
      );
    }
  }

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      WaterDropIndicatorView(
        state: state,
        direction: direction,
        color: color,
        backgroundColor: backgroundColor,
      );
}

/// Renders the WaterDrop droplet, spinner and result icon.
class WaterDropIndicatorView extends StatefulWidget {
  const WaterDropIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    this.color,
    this.backgroundColor,
  });
  final PullRefreshIndicatorState state;
  final double direction;
  final Color? color;
  final Color? backgroundColor;

  @override
  State<WaterDropIndicatorView> createState() => _WaterDropIndicatorViewState();
}

class _WaterDropIndicatorViewState extends State<WaterDropIndicatorView>
    with TickerProviderStateMixin {
  late final _stretch = AnimationController(
    vsync: this,
    lowerBound: 0,
    upperBound: 50,
    duration: _waterDropDuration,
  );
  late final _dismiss = AnimationController(
    vsync: this,
    value: 1,
    duration: _waterDropDuration,
  );
  PullRefreshPhase? _phase;
  bool get _reduced =>
      widget.state.disableAnimations ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WaterDropIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final state = widget.state;
    final changed = _phase != state.phase;
    _phase = state.phase;
    if (state.isPulling) {
      _dismiss.value = 1;
      _stretch.value = waterDropStretch(state.visualOffset);
    } else if (state.phase == PullRefreshPhase.ready && changed) {
      _stretch.value = waterDropStretch(state.releaseOffset);
      if (!_reduced) {
        _stretch.animateTo(0);
        _dismiss.animateTo(0);
      }
    } else if (state.phase != PullRefreshPhase.ready) {
      _stretch.stop();
      _dismiss.stop();
    }
    if (_reduced && !state.isPulling) {
      _stretch.value = 0;
      _dismiss.value = 0;
    }
  }

  Widget _result() {
    final state = widget.state;
    final foreground = widget.color ?? Colors.grey;
    return Flex(
      direction: state.axis == Axis.vertical ? Axis.horizontal : Axis.vertical,
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(switch (state.result) {
          PullRefreshResult.success => Icons.done,
          PullRefreshResult.failure => Icons.close,
          _ => Icons.done_all,
        }, color: foreground),
        SizedBox(
          width: state.axis == Axis.vertical ? 15 : 0,
          height: state.axis == Axis.horizontal ? 15 : 0,
        ),
        Flexible(
          child: Text(
            state.label,
            style: TextStyle(color: foreground),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final vector = state.axisVector * widget.direction;
    return Semantics(
      label: state.label,
      excludeSemantics: true,
      child: state.isPulling || state.phase == PullRefreshPhase.ready
          ? FadeTransition(
              opacity: _dismiss,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedBuilder(
                    animation: _stretch,
                    builder: (context, _) => CustomPaint(
                      painter: WaterDropPainter(
                        stretch: _stretch.value,
                        color: widget.backgroundColor ?? Colors.grey,
                        axis: state.axis,
                        direction: vector.dx + vector.dy,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment(-vector.dx, -vector.dy),
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: vector.dy > 0 ? 12 : 0,
                        bottom: vector.dy < 0 ? 12 : 0,
                        left: vector.dx > 0 ? 12 : 0,
                        right: vector.dx < 0 ? 12 : 0,
                      ),
                      child: Icon(
                        Icons.autorenew,
                        size: 15,
                        color: widget.color ?? Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Center(
              child: state.resultIcon != null
                  ? _result()
                  : SizedBox.square(
                      dimension: 25,
                      child: TickerMode(
                        enabled: !_reduced,
                        child: defaultTargetPlatform == TargetPlatform.iOS
                            ? CupertinoActivityIndicator(
                                animating: !_reduced,
                                color: widget.color,
                              )
                            : CircularProgressIndicator(
                                strokeWidth: 2,
                                color: widget.color,
                              ),
                      ),
                    ),
            ),
    );
  }

  @override
  void dispose() {
    _stretch.dispose();
    _dismiss.dispose();
    super.dispose();
  }
}
