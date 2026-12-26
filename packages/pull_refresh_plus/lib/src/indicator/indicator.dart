import 'dart:async';

import 'package:flutter/widgets.dart';

import 'default_indicator.dart';
import 'indicator_state.dart';
import 'indicator_types.dart';

export 'indicator_state.dart';
export 'indicator_types.dart';

/// Builds the visual appearance for a header or footer state.
typedef PullRefreshIndicatorBuilder =
    Widget Function(BuildContext context, PullRefreshIndicatorState state);

/// Lifecycle animation hook awaited before or after a task.
typedef PullRefreshIndicatorCallback =
    FutureOr<void> Function(PullRefreshIndicatorState state);

/// Independent appearance and presentation settings for a header or footer.
@immutable
class PullRefreshIndicator {
  const PullRefreshIndicator({
    this.builder,
    this.style = PullRefreshStyle.fixed,
    this.processingStyle,
    this.position = IndicatorPosition.above,
    this.triggerDistance,
    this.triggerMode = PullRefreshTriggerMode.anywhere,
    this.triggerWhenReach = false,
    this.haptic = PullRefreshHaptic.none,
    this.safeArea = true,
    this.visibility = PullRefreshVisibility.onDrag,
    this.extent = 56,
    this.completeDuration = Duration.zero,
    PullRefreshIndicatorCallback? onStart,
    PullRefreshIndicatorCallback? onEnd,
  }) : _onStart = onStart,
       _onEnd = onEnd,
       assert(extent > 0 && extent < double.infinity),
       assert(
         triggerDistance == null ||
             (triggerDistance > 0 && triggerDistance < double.infinity),
       );

  /// Custom appearance builder; null uses the role's default card.
  final PullRefreshIndicatorBuilder? builder;

  /// Motion during dragging; does not override an explicit [position].
  final PullRefreshStyle style;

  /// Defaults to [style]; also applies while showing the completion result.
  final PullRefreshStyle? processingStyle;

  /// Layout layer. Behind content, the indicator is revealed at the edge before
  /// following it; custom builds no local indicator. Does not move content.
  final IndicatorPosition position;

  /// Overrides the container's finger-distance threshold for this edge.
  final double? triggerDistance;
  final PullRefreshTriggerMode triggerMode;

  /// Starts the task as soon as the threshold is crossed instead of on release.
  final bool triggerWhenReach;

  /// Fired when a user drag crosses this edge's trigger distance; never for
  /// programmatic, initial or automatic tasks.
  final PullRefreshHaptic haptic;
  final bool safeArea;
  final PullRefreshVisibility visibility;

  /// Indicator extent along the main axis: height vertically, width horizontally.
  final double extent;

  /// Time to show success/failure/no-more before returning to idle.
  /// Zero preserves the original immediate dismissal.
  final Duration completeDuration;

  /// The wave may occupy the exposed pull space instead of a fixed box.
  double layoutExtent(PullRefreshIndicatorState state) => extent;

  /// Keeps the appearance mounted while a cancelled or completed pull retracts.
  /// The appearance owns this animation; fixed layouts still leave content in place.
  bool get keepVisibleDuringRetraction => false;
  final PullRefreshIndicatorCallback? _onStart;
  final PullRefreshIndicatorCallback? _onEnd;

  /// Builds appearance and its animations; layouts do not animate opacity.
  /// Subclasses can return their own stateful widget.
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      builder?.call(context, state) ?? DefaultPullIndicator(state: state);

  /// Awaited before the refresh/load task in [PullRefreshPhase.ready].
  FutureOr<void> onStart(PullRefreshIndicatorState state) =>
      _onStart?.call(state);

  /// Awaited after result dwell in [PullRefreshPhase.ending], with the task result.
  FutureOr<void> onEnd(PullRefreshIndicatorState state) => _onEnd?.call(state);
}
