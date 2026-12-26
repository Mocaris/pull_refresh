import 'package:flutter/widgets.dart';

import 'indicator_types.dart';
import '../core/localizations.dart';

/// Return null to use [PullRefreshIndicatorState.defaultLabel].
typedef PullRefreshLabelBuilder =
    String? Function(PullRefreshIndicatorState state);

/// State passed to indicator build methods and controller snapshots.
@immutable
class PullRefreshIndicatorState {
  const PullRefreshIndicatorState({
    required this.isHeader,
    this.axisDirection = AxisDirection.down,
    this.disableAnimations = false,
    this.velocity = 0,
    this.safeOffset = 0,
    this.viewportDimension = 0,
    this.phase = PullRefreshPhase.idle,
    this.result = PullRefreshResult.none,
    this.noMore = false,
    this.labelBuilder,
    this.localizations,
    required this.offset,
    required this.triggerDistance,
    double? visualOffset,
    double? releaseOffset,
  }) : visualOffset = visualOffset ?? offset,
       releaseOffset = releaseOffset ?? visualOffset ?? offset;

  final bool isHeader;
  final AxisDirection axisDirection;

  /// Lets appearance lifecycle hooks skip animation waits with reduced motion.
  final bool disableAnimations;

  /// Visual pull velocity in pixels per second, towards the active edge.
  final double velocity;
  final double safeOffset;
  final double viewportDimension;
  Axis get axis => axisDirectionToAxis(axisDirection);

  /// Unit vector towards the scroll end, independent of the indicator role.
  Offset get axisVector => switch (axisDirection) {
    AxisDirection.down => const Offset(0, 1),
    AxisDirection.up => const Offset(0, -1),
    AxisDirection.right => const Offset(1, 0),
    AxisDirection.left => const Offset(-1, 0),
  };

  /// The core owns dragging, task execution, ending and retraction timing.
  final PullRefreshPhase phase;

  /// Task result, independent of drag phase or externally disabled loading.
  final PullRefreshResult result;

  /// Footer availability, including result-driven noMore and hasMore: false.
  /// Independent of the current gesture phase and task result.
  final bool noMore;
  final PullRefreshLabelBuilder? labelBuilder;

  /// Installed localization; null falls back to built-in Chinese labels.
  final PullRefreshLocalizations? localizations;

  /// Finger distance during a pull; held indicator extent during a task.
  final double offset;

  /// Damped visual distance, including the release/return animation.
  final double visualOffset;

  /// Visual distance at release, stable throughout a running lifecycle.
  final double releaseOffset;
  final double triggerDistance;
  double get progress => (offset / triggerDistance).clamp(0, 1);

  /// Custom text with the original state-dependent label as fallback.
  String get label => labelBuilder?.call(this) ?? defaultLabel;

  /// Localized when a [PullRefreshLocalizations] delegate is installed,
  /// otherwise Chinese. Use this rather than label inside a labelBuilder.
  String get defaultLabel =>
      (localizations ?? PullRefreshLocalizations.zh).label(this);
}
