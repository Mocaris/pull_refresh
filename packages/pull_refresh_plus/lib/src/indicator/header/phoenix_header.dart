import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../header.dart';
import '../indicator.dart';
import '../indicators/phoenix_indicator.dart';

/// Phoenix scene header with city, sky and sun animation.
class PullPhoenixHeader extends PullRefreshHeader with PhoenixAppearance {
  const PullPhoenixHeader({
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
