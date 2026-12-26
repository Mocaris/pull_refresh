import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../footer.dart';
import '../indicator.dart';
import '../indicators/classic_indicator.dart';

/// Classic arrow, progress spinner and status-text footer.
class PullClassicFooter extends PullRefreshFooter with ClassicAppearance {
  const PullClassicFooter({
    super.style = PullRefreshStyle.follow,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent = 56,
    super.completeDuration = const Duration(milliseconds: 400),
    super.onStart,
    super.onEnd,
    this.color,
  });

  @override
  final Color? color;

  @override
  IconData get arrow => Icons.arrow_upward;
}
