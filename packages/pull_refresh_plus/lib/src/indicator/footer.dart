import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import 'default_indicator.dart';
import 'indicator.dart';

/// Base footer indicator; uses the default card or a custom [builder].
class PullRefreshFooter extends PullRefreshIndicator {
  const PullRefreshFooter({
    super.builder,
    super.style,
    super.processingStyle,
    super.position,
    super.triggerDistance,
    super.triggerMode,
    super.triggerWhenReach,
    super.haptic,
    super.safeArea,
    super.visibility,
    super.extent,
    super.completeDuration,
    super.onStart,
    super.onEnd,
  });

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      builder?.call(context, state) ??
      DefaultPullIndicator(state: state, idleIcon: Icons.arrow_upward);
}
