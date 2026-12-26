import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/water_drop_indicator.dart';
import '../footer.dart';

/// WaterDrop footer with stretched droplet and fade-out animation.
class PullWaterDropFooter extends PullRefreshFooter with WaterDropAppearance {
  const PullWaterDropFooter({
    super.style = PullRefreshStyle.unFollow,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 60,
    super.completeDuration = const Duration(milliseconds: 600),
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
