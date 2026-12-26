import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../core/pull_session.dart';
import 'secondary.dart';

/// Owns the header's two-level animation, phase and drag transitions.
class PullSecondaryController extends ChangeNotifier {
  static final _defaultSpring = const BouncingScrollPhysics().spring;
  PullSecondaryController({
    required TickerProvider vsync,
    required PullRefreshSession Function() configuration,
    required double Function() viewportDimension,
    required double Function() visualPullOffset,
    required bool Function() disableAnimations,
    required VoidCallback onCancelNormalDrag,
  }) : _configuration = configuration,
       _viewportDimension = viewportDimension,
       _visualPullOffset = visualPullOffset,
       _disableAnimations = disableAnimations,
       _onCancelNormalDrag = onCancelNormalDrag,
       _animation = AnimationController.unbounded(vsync: vsync) {
    _animation.addListener(_onAnimationChanged);
  }

  final PullRefreshSession Function() _configuration;
  final double Function() _viewportDimension;
  final double Function() _visualPullOffset;
  final bool Function() _disableAnimations;
  final VoidCallback _onCancelNormalDrag;
  final AnimationController _animation;
  PullRefreshSecondaryPhase _phase = PullRefreshSecondaryPhase.idle;
  bool _dragging = false;
  bool _disposed = false;

  PullRefreshSecondaryPhase get phase => _phase;
  bool get dragging => _dragging;

  /// True while a configured secondary page is open, animating or previewed.
  bool get active =>
      _configuration().secondaryHeader != null &&
      (_phase != PullRefreshSecondaryPhase.idle || _animation.value > 0);

  /// True when a pointer down should retract the open panel.
  bool get openish =>
      _configuration().secondaryHeader != null &&
      (_phase == PullRefreshSecondaryPhase.opening ||
          _phase == PullRefreshSecondaryPhase.open ||
          _phase == PullRefreshSecondaryPhase.closing);

  bool get hasResidualState =>
      _phase != PullRefreshSecondaryPhase.idle || _animation.value > 0;

  /// True while idle or closing, so controller open may start or reverse it.
  bool get canOpenFromController =>
      _phase == PullRefreshSecondaryPhase.closing ||
      (_phase == PullRefreshSecondaryPhase.idle && _animation.value == 0);

  double extentFor(PullRefreshSecondary secondary) =>
      secondary.extent ?? _viewportDimension();

  PullRefreshSecondaryState stateFor(
    PullRefreshSecondary secondary, {
    required AxisDirection axisDirection,
    required double viewportDimension,
  }) {
    final extent = extentFor(secondary);
    final offset = _animation.value
        .clamp(0.0, math.max(0.0, extent))
        .toDouble();
    return PullRefreshSecondaryState(
      phase: _phase,
      offset: offset,
      extent: extent,
      axisDirection: axisDirection,
      viewportDimension: viewportDimension,
    );
  }

  bool armedForRelease({
    required bool pullingHeader,
    required double distance,
    required PullRefreshSession configuration,
  }) {
    final secondary = configuration.secondaryHeader;
    return secondary != null &&
        pullingHeader &&
        distance >= secondary.triggerDistance + configuration.safeOffset(true);
  }

  void syncPreview({required bool pullingHeader, required double distance}) {
    final configuration = _configuration();
    final secondary = configuration.secondaryHeader;
    if (secondary == null || !pullingHeader) return;
    final extent = extentFor(secondary);
    final threshold =
        secondary.triggerDistance + configuration.safeOffset(true);
    if (extent > 0 && distance >= threshold) {
      final next = math.min(math.max(0.0, _visualPullOffset()), extent);
      if (_phase != PullRefreshSecondaryPhase.armed) {
        _phase = PullRefreshSecondaryPhase.armed;
        notifyListeners();
      }
      _animation.value = next;
    } else if (_phase == PullRefreshSecondaryPhase.armed) {
      _phase = PullRefreshSecondaryPhase.idle;
      notifyListeners();
      _animation.value = 0;
    }
  }

  void resetPreview() {
    if (_phase != PullRefreshSecondaryPhase.armed) return;
    _phase = PullRefreshSecondaryPhase.idle;
    notifyListeners();
    _animation.value = 0;
  }

  void startOpenDrag() {
    _animation.stop();
    _phase = PullRefreshSecondaryPhase.open;
    _dragging = true;
    notifyListeners();
  }

  void dragBy(double delta) {
    final secondary = _configuration().secondaryHeader;
    if (secondary == null) return;
    final extent = extentFor(secondary);
    final next = (_animation.value + delta)
        .clamp(0.0, math.max(0.0, extent))
        .toDouble();
    _animation.value = next;
    final willClose =
        next <= 0 || extent - next >= secondary.closeTriggerDistance;
    final nextPhase = willClose
        ? PullRefreshSecondaryPhase.closing
        : PullRefreshSecondaryPhase.open;
    if (_phase != nextPhase) {
      _phase = nextPhase;
      notifyListeners();
    }
  }

  void endDrag({bool cancelled = false}) {
    _dragging = false;
    final secondary = _configuration().secondaryHeader;
    if (secondary == null) return;
    final extent = extentFor(secondary);
    if (extent <= 0) {
      unawaited(
        _animate(
          0,
          phase: PullRefreshSecondaryPhase.closing,
          endPhase: PullRefreshSecondaryPhase.idle,
        ),
      );
      return;
    }
    final offset = _animation.value;
    final shouldClose =
        !cancelled &&
        (offset <= 0 || extent - offset >= secondary.closeTriggerDistance);
    unawaited(
      shouldClose
          ? _animate(
              0,
              phase: PullRefreshSecondaryPhase.closing,
              endPhase: PullRefreshSecondaryPhase.idle,
            )
          : _animate(
              extent,
              phase: PullRefreshSecondaryPhase.opening,
              endPhase: PullRefreshSecondaryPhase.open,
            ),
    );
  }

  void openFromPull() {
    final secondary = _configuration().secondaryHeader;
    if (secondary == null) {
      _onCancelNormalDrag();
      return;
    }
    final extent = extentFor(secondary);
    if (extent <= 0) {
      _onCancelNormalDrag();
      return;
    }
    _animation.value = math.min(math.max(0.0, _visualPullOffset()), extent);
    _phase = PullRefreshSecondaryPhase.opening;
    notifyListeners();
    _onCancelNormalDrag();
    unawaited(
      _animate(
        extent,
        phase: PullRefreshSecondaryPhase.opening,
        endPhase: PullRefreshSecondaryPhase.open,
      ),
    );
  }

  Future<void> openFromController() async {
    final secondary = _configuration().secondaryHeader;
    if (secondary == null || !canOpenFromController) return;
    final extent = extentFor(secondary);
    if (extent <= 0) return;
    if (_phase == PullRefreshSecondaryPhase.closing) {
      _animation.stop();
    } else {
      _animation.value = 0;
    }
    await _animate(
      extent,
      phase: PullRefreshSecondaryPhase.opening,
      endPhase: PullRefreshSecondaryPhase.open,
    );
  }

  Future<void> closeFromController() async {
    if (_phase == PullRefreshSecondaryPhase.idle) return;
    if (_phase == PullRefreshSecondaryPhase.armed) {
      resetPreview();
      _onCancelNormalDrag();
      return;
    }
    if (_phase == PullRefreshSecondaryPhase.closing) return;
    if (_phase == PullRefreshSecondaryPhase.opening) _animation.stop();
    await _animate(
      0,
      phase: PullRefreshSecondaryPhase.closing,
      endPhase: PullRefreshSecondaryPhase.idle,
    );
  }

  /// Clears state when the host removes [PullRefreshSecondary] while active.
  void discard() {
    if (!hasResidualState) return;
    _animation.stop();
    _animation.value = 0;
    _phase = PullRefreshSecondaryPhase.idle;
    notifyListeners();
  }

  Future<void> _animate(
    double target, {
    required PullRefreshSecondaryPhase phase,
    required PullRefreshSecondaryPhase endPhase,
  }) async {
    if (_disposed) return;
    _phase = phase;
    notifyListeners();
    final configuration = _configuration();
    final secondary = configuration.secondaryHeader;
    if (secondary == null) return;
    final extent = extentFor(secondary);
    if (extent <= 0) {
      _phase = PullRefreshSecondaryPhase.idle;
      notifyListeners();
      return;
    }
    final current = _animation.value;
    if (current == target || _disableAnimations()) {
      _animation.value = target;
    } else {
      try {
        final simulation = SpringSimulation(
          configuration.physics.spring ?? _defaultSpring,
          current,
          target,
          0,
          tolerance: const Tolerance(distance: .5, velocity: .5),
        );
        await _animation
            .animateWith(ClampedSimulation(simulation, xMin: 0, xMax: extent))
            .orCancel;
        if (_disposed) return;
        _animation.value = target;
      } on TickerCanceled {
        return;
      }
    }
    if (_disposed) return;
    if (_phase == phase) {
      _phase = endPhase;
      if (endPhase == PullRefreshSecondaryPhase.idle) {
        _animation.value = 0;
      }
      notifyListeners();
    }
  }

  void _onAnimationChanged() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _animation.removeListener(_onAnimationChanged);
    _animation.dispose();
    super.dispose();
  }
}
