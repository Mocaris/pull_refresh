import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/water_drop_material_indicator.dart';
import '../footer.dart';

/// WaterDropMaterial footer with curved tether and disc animation.
class PullWaterDropMaterialFooter extends PullRefreshFooter
    with WaterDropMaterialAppearance {
  const PullWaterDropMaterialFooter({
    super.style = PullRefreshStyle.fixed,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 80,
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
