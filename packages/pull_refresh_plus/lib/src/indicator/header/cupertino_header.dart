import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/cupertino_indicator.dart';
import '../header.dart';

/// Cupertino tick-style header modeled on CupertinoSliverRefreshControl.
class PullCupertinoHeader extends PullRefreshHeader with CupertinoAppearance {
  const PullCupertinoHeader({
    super.style = PullRefreshStyle.follow,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 60,
    super.completeDuration = Duration.zero,
    super.onStart,
    super.onEnd,
    this.color,
  });

  @override
  final Color? color;

  @override
  double get direction => 1;
}
