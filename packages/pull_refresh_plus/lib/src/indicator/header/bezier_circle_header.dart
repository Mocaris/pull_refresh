import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/bezier_circle_indicator.dart';
import '../header.dart';

/// BezierCircle header with a spinning ring and ball-drop completion.
class PullBezierCircleHeader extends PullRefreshHeader
    with BezierCircleAppearance {
  const PullBezierCircleHeader({
    super.style = PullRefreshStyle.follow,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 100,
    super.completeDuration = Duration.zero,
    super.onStart,
    super.onEnd,
    this.color,
    this.backgroundColor,
  });

  @override
  final Color? color;
  @override
  final Color? backgroundColor;

  @override
  double get direction => 1;
}
