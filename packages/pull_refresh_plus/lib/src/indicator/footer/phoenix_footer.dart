import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../footer.dart';
import '../indicator.dart';
import '../indicators/phoenix_indicator.dart';

/// Phoenix scene footer with city, sky and sun animation.
class PullPhoenixFooter extends PullRefreshFooter with PhoenixAppearance {
  const PullPhoenixFooter({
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
    super.completeDuration = const Duration(milliseconds: 1000),
    super.onStart,
    super.onEnd,
    this.skyColor = Colors.blue,
  });

  @override
  final Color skyColor;
}
