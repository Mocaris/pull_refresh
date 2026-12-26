import 'package:flutter/widgets.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

typedef TestIndicatorBuilder =
    Widget Function(BuildContext context, PullRefreshIndicatorState state);

/// Test-only header helper since production header/footer no longer accept a
/// builder callback.
class TestHeader extends PullRefreshHeader {
  const TestHeader({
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
    this.builder,
  });

  final TestIndicatorBuilder? builder;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      builder?.call(context, state) ?? const SizedBox.shrink();
}

/// Test-only footer helper since production header/footer no longer accept a
/// builder callback.
class TestFooter extends PullRefreshFooter {
  const TestFooter({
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
    this.builder,
  });

  final TestIndicatorBuilder? builder;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      builder?.call(context, state) ?? const SizedBox.shrink();
}
