import 'dart:async';

import 'package:flutter/widgets.dart';

import 'indicator_state.dart';
import 'indicator_types.dart';

export 'indicator_state.dart';
export 'indicator_types.dart';

/// Lifecycle animation hook awaited before or after a task.
typedef PullRefreshIndicatorCallback =
    FutureOr<void> Function(PullRefreshIndicatorState state);

/// Base configuration for a header or footer indicator.
///
/// Subclasses implement [build] to render their appearance and animations.
@immutable
abstract class PullRefreshIndicator {
  const PullRefreshIndicator({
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

  /// Builds the appearance and its animations for [state].
  ///
  /// Implementations own their stateful widgets and animation controllers;
  /// shared layout code does not add opacity animations.
  Widget build(BuildContext context, PullRefreshIndicatorState state);

  /// Awaited before the refresh/load task in [PullRefreshPhase.ready].
  FutureOr<void> onStart(PullRefreshIndicatorState state) =>
      _onStart?.call(state);

  /// Awaited after result dwell in [PullRefreshPhase.ending], with the task result.
  FutureOr<void> onEnd(PullRefreshIndicatorState state) => _onEnd?.call(state);
}
