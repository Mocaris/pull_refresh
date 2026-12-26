import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../header.dart';
import '../indicator.dart';
import '../indicators/taurus_indicator.dart';

/// Taurus scene header with airplane, clouds and wind animation.
class PullTaurusHeader extends PullRefreshHeader with TaurusAppearance {
  const PullTaurusHeader({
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
    super.completeDuration = const Duration(milliseconds: 250),
    super.onStart,
    super.onEnd,
    this.skyColor = Colors.blue,
  });

  @override
  final Color skyColor;

  @override
  double get direction => 1;
}
