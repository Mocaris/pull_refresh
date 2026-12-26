import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../indicator/indicator.dart';
import 'refresh_physics.dart';
import '../indicator/styles/indicator_styles.dart';
import '../indicator/styles/indicator_style_transition.dart';

/// Indicator and content animate independently when presentation styles change.
class PullMotion {
  PullMotion(TickerProvider vsync)
    : visual = AnimationController.unbounded(vsync: vsync),
      content = AnimationController.unbounded(vsync: vsync),
      presentation = AnimationController.unbounded(vsync: vsync, value: 1);

  static const _physics = BouncingScrollPhysics();
  final AnimationController visual;
  final AnimationController content;
  final AnimationController presentation;
  PullRefreshPhysics configuration = const PullRefreshPhysics();
  final _styles = IndicatorStyleTransition();
  Future<void> _styleSettled = Future<void>.value();
  double _startVisual = 0;
  double _startContent = 0;
  double _viewportExtent = 1;
  bool _disposed = false;

  bool get visible =>
      visual.value > 0 || content.value > 0 || presentation.isAnimating;

  IndicatorGeometry indicatorGeometry(double offset, double extent) =>
      _styles.geometry(offset, extent, presentation.value);

  void transitionStyle(
    PullRefreshStyle style, {
    required bool disableAnimations,
    bool immediate = false,
  }) {
    _styles.begin(indicatorStyleLayout(style), presentation.value);
    presentation.value = 0;
    _styleSettled = _settle(
      presentation,
      1,
      disableAnimations || immediate || _styles.unchanged,
      configuration.maxOverOffset,
    );
  }

  void start(double viewportExtent) {
    visual.stop();
    content.stop();
    _startVisual = visual.value;
    _startContent = content.value;
    _viewportExtent = viewportExtent;
  }

  void resetStart() {
    _startVisual = 0;
    _startContent = 0;
  }

  /// Updates visual and content offsets from finger distance with progressive
  /// resistance; both are clamped independently to [maxOverOffset].
  void drag(
    double distance, {
    required bool movesContent,
    required double maxOverOffset,
  }) {
    // Integrate the iOS friction curve so event size does not affect resistance.
    final scaled = configuration.dragFactor * distance;
    final offset = (_viewportExtent * scaled / (_viewportExtent + scaled))
        .clamp(0.0, maxOverOffset);
    visual.value = (_startVisual + offset).clamp(0.0, maxOverOffset);
    content.value = (_startContent + (movesContent ? offset : 0)).clamp(
      0.0,
      maxOverOffset,
    );
  }

  /// Settles indicator and content to zero, including any in-flight style
  /// transition so callers can await the full visual end state.
  Future<void> settle(
    double visualTarget,
    double contentTarget, {
    required bool disableAnimations,
    required double maxOverOffset,
  }) async => Future.wait([
    _settle(
      visual,
      visualTarget.clamp(0.0, maxOverOffset),
      disableAnimations,
      maxOverOffset,
    ),
    _settle(
      content,
      contentTarget.clamp(0.0, maxOverOffset),
      disableAnimations,
      maxOverOffset,
    ),
    _styleSettled,
  ]);

  Future<void> _settle(
    AnimationController controller,
    double target,
    bool disableAnimations,
    double maxOverOffset,
  ) async {
    if (controller.value == target) {
      controller.stop();
      return;
    }
    if (disableAnimations) {
      controller.value = target;
      return;
    }
    try {
      final simulation = SpringSimulation(
        configuration.spring ?? _physics.spring,
        controller.value,
        target,
        0,
        tolerance: controller == presentation
            ? const Tolerance(distance: .001, velocity: .001)
            : const Tolerance(distance: .5, velocity: .5),
      );
      await controller
          .animateWith(
            controller != presentation && maxOverOffset.isFinite
                ? ClampedSimulation(simulation, xMin: 0, xMax: maxOverOffset)
                : simulation,
          )
          .orCancel;
      if (!_disposed) controller.value = target;
    } on TickerCanceled {
      // An interrupted retraction belongs to the next gesture.
    }
  }

  void dispose() {
    _disposed = true;
    visual.dispose();
    content.dispose();
    presentation.dispose();
  }
}
