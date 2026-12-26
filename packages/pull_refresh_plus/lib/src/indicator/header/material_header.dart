import 'package:flutter/widgets.dart';

import '../indicator.dart';
import '../indicators/material_indicator.dart';
import '../header.dart';

/// Material floating-disc header modeled on Flutter RefreshIndicator.
class PullMaterialHeader extends PullRefreshHeader with MaterialAppearance {
  const PullMaterialHeader({
    super.style = PullRefreshStyle.fixed,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 89,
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
