// Adapted to Flutter CupertinoSliverRefreshControl; see THIRD_PARTY_NOTICES.md.
import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoIcons;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'indicator_support.dart';

/// Reveals ticks, spins once armed and shrinks with the retracting space.
mixin CupertinoAppearance on PullRefreshIndicator {
  double get direction;
  Color? get color;

  @override
  bool get keepVisibleDuringRetraction => true;

  @override
  double layoutExtent(PullRefreshIndicatorState state) =>
      style == PullRefreshStyle.follow ? state.visualOffset : extent;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      CupertinoIndicatorView(state: state, direction: direction, color: color);
}

/// Renders the Cupertino tick indicator and activity spinner.
class CupertinoIndicatorView extends StatefulWidget {
  const CupertinoIndicatorView({
    super.key,
    required this.state,
    required this.direction,
    this.color,
  });

  final PullRefreshIndicatorState state;
  final double direction;
  final Color? color;

  @override
  State<CupertinoIndicatorView> createState() => _CupertinoIndicatorViewState();
}

class _CupertinoIndicatorViewState extends State<CupertinoIndicatorView> {
  static const _radius = 14.0;
  static const _margin = 16.0;
  static const _opacityCurve = Interval(0, .35, curve: Curves.easeInOut);
  double _pullProgress = 0;
  double _pullExtent = 0;

  @override
  void initState() {
    super.initState();
    _rememberPull();
  }

  @override
  void didUpdateWidget(CupertinoIndicatorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.resultIcon != null && widget.state.isPulling) {
      _pullProgress = 0;
      _pullExtent = widget.state.visualOffset;
    }
    _rememberPull();
  }

  void _rememberPull() {
    if (widget.state.phase == PullRefreshPhase.drag ||
        widget.state.phase == PullRefreshPhase.armed) {
      _pullProgress = widget.state.progress;
      _pullExtent = widget.state.visualOffset;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final reduced =
        state.disableAnimations ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final result =
        state.result == PullRefreshResult.success ||
        state.result == PullRefreshResult.failure;
    final remaining = (state.visualOffset / state.triggerDistance).clamp(
      0.0,
      1.0,
    );
    // Finger progress and damped space differ; preserve the release frame on cancellation.
    final returning =
        state.phase == PullRefreshPhase.idle ||
        (state.phase == PullRefreshPhase.retracting &&
            state.result == PullRefreshResult.none);
    final progress = returning
        ? (_pullExtent > 0
              ? _pullProgress *
                    (state.visualOffset / _pullExtent).clamp(0.0, 1.0)
              : remaining)
        : state.progress;
    final vertical = state.axis == Axis.vertical;
    final vector = state.axisVector * widget.direction;
    final leading = vertical ? vector.dy > 0 : vector.dx > 0;

    Widget indicator;
    if (state.isNoMore) {
      indicator = Center(
        child: Icon(CupertinoIcons.archivebox, color: widget.color),
      );
    } else if ((result && remaining <= .1) || (returning && progress == 0)) {
      indicator = const SizedBox.shrink();
    } else {
      final pulling = returning || state.phase == PullRefreshPhase.drag;
      final spinner = pulling
          ? Opacity(
              opacity: _opacityCurve.transform(progress),
              child: CupertinoActivityIndicator.partiallyRevealed(
                radius: _radius,
                color: widget.color,
                progress: progress,
              ),
            )
          : CupertinoActivityIndicator(
              radius: _radius * (result ? remaining : 1),
              color: widget.color,
              animating: !reduced,
            );
      indicator = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: vertical ? (leading ? _margin : null) : 0,
            bottom: vertical ? (leading ? null : _margin) : 0,
            left: vertical ? 0 : (leading ? _margin : null),
            right: vertical ? 0 : (leading ? null : _margin),
            child: spinner,
          ),
        ],
      );
    }
    return Semantics(label: state.label, child: indicator);
  }
}
