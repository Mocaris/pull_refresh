import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/bezier_circle_indicator.dart';
import '../footer.dart';

/// BezierCircle footer with a spinning ring and ball-drop completion.
class PullBezierCircleFooter extends PullRefreshFooter
    with BezierCircleAppearance {
  const PullBezierCircleFooter({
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
  double get direction => -1;
}
