import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/bezier_indicator.dart';
import '../footer.dart';

/// Bezier footer with seven balls merging into an hourglass.
class PullBezierFooter extends PullRefreshFooter with BezierAppearance {
  const PullBezierFooter({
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
    super.completeDuration = const Duration(milliseconds: 300),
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
