import 'package:flutter/widgets.dart';

/// Builds the secondary (two-level) page for its current state.
/// Builds the secondary page content for [state].
typedef PullRefreshSecondaryBuilder =
    Widget Function(BuildContext context, PullRefreshSecondaryState state);

/// Lifecycle of the header's two-level (secondary) page.
enum PullRefreshSecondaryPhase {
  /// Closed; normal pull and refresh behavior.
  idle,

  /// Pulled past the secondary trigger distance, waiting for release.
  armed,

  /// Animating from closed/retracted to fully open.
  opening,

  /// Open (or retracting less than closeTriggerDistance); drags retract or
  /// reopen it and release keeps it open.
  open,

  /// Retracting during an open drag or animating closed after release.
  closing,
}

/// Configuration for the header's two-level page.
///
/// Only available on the header edge. The user pulls past [triggerDistance]
/// and releases to open [builder], with or without an `onRefresh` callback;
/// while open, drags retract the panel and release closes it once
/// [closeTriggerDistance] is exceeded. Same-axis scrollables and
/// [PullRefreshIgnore] inside the panel keep their own drags.
/// Controller methods [PullRefreshController.openHeaderSecondary] and
/// [PullRefreshController.closeHeaderSecondary] can also open and close it.
@immutable
class PullRefreshSecondary {
  const PullRefreshSecondary({
    required this.builder,
    this.triggerDistance = 160,
    this.extent,
    this.closeTriggerDistance = 70,
  }) : assert(triggerDistance > 0 && triggerDistance < double.infinity),
       assert(extent == null || (extent > 0 && extent < double.infinity)),
       assert(extent == null || extent > triggerDistance),
       assert(extent == null || extent > closeTriggerDistance),
       assert(
         closeTriggerDistance > 0 && closeTriggerDistance < double.infinity,
       );

  /// Builds the panel content; receives the live secondary state.
  final PullRefreshSecondaryBuilder builder;

  /// Finger distance beyond the header boundary needed to arm the panel.
  final double triggerDistance;

  /// Open size along the main axis; defaults to the viewport dimension.
  final double? extent;

  /// Retraction needed while open before releasing closes the panel.
  final double closeTriggerDistance;
}

/// State passed to [PullRefreshSecondary.builder] and its layout.
@immutable
class PullRefreshSecondaryState {
  const PullRefreshSecondaryState({
    required this.phase,
    required this.offset,
    required this.extent,
    required this.axisDirection,
    required this.viewportDimension,
  });

  /// Current secondary panel lifecycle phase.
  final PullRefreshSecondaryPhase phase;

  /// Currently revealed size along the main axis, from 0 to [extent].
  final double offset;

  /// Resolved open size (configured extent or viewport dimension).
  final double extent;

  /// Main-axis direction of the owning scroll view.
  final AxisDirection axisDirection;

  /// Viewport size along the main axis.
  final double viewportDimension;

  /// Main axis of the secondary panel.
  Axis get axis => axisDirectionToAxis(axisDirection);

  /// Normalized reveal progress from 0 to 1.
  double get progress => extent > 0 ? (offset / extent).clamp(0.0, 1.0) : 0;

  /// True while the panel is retracted enough to close on release.
  bool get willClose => phase == PullRefreshSecondaryPhase.closing;
}

/// Positions the secondary page at the header edge for the current axis.
Widget buildPullSecondaryPanel({
  required PullRefreshSecondary secondary,
  required PullRefreshSecondaryState state,
}) {
  final offset = state.offset;
  final content = ClipRect(
    key: const ValueKey('pull-refresh-secondary'),
    child: Builder(builder: (context) => secondary.builder(context, state)),
  );
  return switch (state.axisDirection) {
    AxisDirection.down => Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: offset,
      child: content,
    ),
    AxisDirection.up => Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: offset,
      child: content,
    ),
    AxisDirection.right => Positioned(
      top: 0,
      bottom: 0,
      left: 0,
      width: offset,
      child: content,
    ),
    AxisDirection.left => Positioned(
      top: 0,
      bottom: 0,
      right: 0,
      width: offset,
      child: content,
    ),
  };
}
