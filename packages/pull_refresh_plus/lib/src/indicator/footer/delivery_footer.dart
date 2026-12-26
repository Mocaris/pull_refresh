import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../footer.dart';
import '../indicator.dart';
import '../indicators/delivery_indicator.dart';

/// Delivery scene footer with balloon and cloud animation.
class PullDeliveryFooter extends PullRefreshFooter with DeliveryAppearance {
  const PullDeliveryFooter({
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
  double get direction => -1;
}
