import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;

import '../indicator/indicator_types.dart';

/// Plays the configured haptic once at the trigger threshold.
void playPullRefreshHaptic(PullRefreshHaptic haptic) {
  switch (haptic) {
    case PullRefreshHaptic.none:
      return;
    case PullRefreshHaptic.selectionClick:
      unawaited(HapticFeedback.selectionClick());
    case PullRefreshHaptic.lightImpact:
      unawaited(HapticFeedback.lightImpact());
    case PullRefreshHaptic.mediumImpact:
      unawaited(HapticFeedback.mediumImpact());
    case PullRefreshHaptic.heavyImpact:
      unawaited(HapticFeedback.heavyImpact());
    case PullRefreshHaptic.vibrate:
      unawaited(HapticFeedback.vibrate());
  }
}
