import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../footer.dart';
import '../indicator.dart';
import '../indicators/taurus_indicator.dart';

/// Taurus scene footer with airplane, clouds and wind animation.
class PullTaurusFooter extends PullRefreshFooter with TaurusAppearance {
  const PullTaurusFooter({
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
  double get direction => -1;
}
