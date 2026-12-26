import 'indicator.dart';

/// Abstract base for header indicators.
///
/// Subclasses implement [build] to render their appearance and animations.
abstract class PullRefreshHeader extends PullRefreshIndicator {
  const PullRefreshHeader({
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
}
