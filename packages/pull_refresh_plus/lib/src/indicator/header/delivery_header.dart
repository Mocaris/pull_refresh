import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../header.dart';
import '../indicator.dart';
import '../indicators/delivery_indicator.dart';

/// Delivery scene header with balloon and cloud animation.
class PullDeliveryHeader extends PullRefreshHeader with DeliveryAppearance {
  const PullDeliveryHeader({
    super.style = PullRefreshStyle.follow,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 150,
    super.completeDuration = const Duration(milliseconds: 100),
    super.onStart,
    super.onEnd,
    this.skyColor = Colors.transparent,
  });

  @override
  final Color skyColor;

  @override
  double get direction => 1;
}
