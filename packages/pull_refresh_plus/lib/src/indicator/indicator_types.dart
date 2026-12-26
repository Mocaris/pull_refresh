import 'dart:async';

/// Task result; legacy void callbacks succeed.
enum PullRefreshResult {
  /// No result before completion or after reset; may also be returned by a task.
  none,
  success,
  failure,
  noMore,
}

/// Return a PullRefreshResult, void/null, or a Future of either.
/// Other legacy returns still succeed, with a debug-only diagnostic.
typedef PullRefreshCallback = FutureOr<dynamic> Function();

/// Motion of the indicator and content at the scroll start/end edge.
/// Paint order is configured separately with [IndicatorPosition].
enum PullRefreshStyle {
  /// Stays at the edge; leaves content in place.
  fixed,

  /// Moves with the pulled content.
  follow,

  /// Follows until fully revealed, then stays at the edge.
  unFollow,
}

/// Indicator layout layer, independent of [PullRefreshStyle] motion.
enum IndicatorPosition {
  /// Paints above the content.
  above,

  /// Paints behind the content, clipped to the revealed area.
  behind,

  /// Omits the local indicator; use controller state to build it elsewhere.
  custom,
}

/// Whether the pointer must start at the corresponding scroll-chain boundary.
enum PullRefreshTriggerMode {
  /// Pulls may start after scrolling to the boundary within the same drag.
  anywhere,

  /// The pointer must press while the whole chain is already at the boundary.
  onEdge,
}

/// Haptic feedback fired once when a user pull reaches the trigger distance.
/// Mirrors Flutter's [HapticFeedback] styles; [none] keeps it silent.
enum PullRefreshHaptic {
  /// No vibration.
  none,

  /// Short selection click.
  selectionClick,

  /// Light impact feedback.
  lightImpact,

  /// Medium impact feedback.
  mediumImpact,

  /// Heavy impact feedback.
  heavyImpact,

  /// Platform vibrate feedback.
  vibrate,
}

/// When a header or footer appearance is shown.
enum PullRefreshVisibility {
  /// Visible while dragging, processing, showing a result and retracting.
  onDrag,

  /// Visible only while a task is running or showing its result.
  processing,

  /// Always visible at the viewport edge.
  always,

  /// Hidden while tasks still trigger normally.
  hidden,

  /// Like [always] while the content cannot scroll (empty or shorter than the
  /// viewport); otherwise behaves like [onDrag].
  contentEmpty,
}

/// Visual lifecycle, independent of the task result and footer availability.
enum PullRefreshPhase {
  /// No active pull, task or result.
  idle,

  /// Pulling below the trigger threshold.
  drag,

  /// Pulling at or beyond the trigger threshold, waiting for release.
  armed,

  /// Task accepted; the indicator's onStart hook is running.
  ready,

  /// The refresh/load callback is running.
  processing,

  /// Task completed; showing the result for `completeDuration`.
  result,

  /// Running the indicator's onEnd hook.
  ending,

  /// Returning the indicator and content to the resting position.
  retracting,
}
