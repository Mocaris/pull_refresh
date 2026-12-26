import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../controller/controller.dart';
import '../indicator/indicator.dart';
import '../indicator/indicator_notifier.dart';
import '../gesture/pull_gesture.dart';
import '../gesture/pull_haptic.dart';
import '../gesture/pull_hit_path.dart';
import 'pull_motion.dart';
import 'pull_session.dart';
import '../gesture/scroll_chain.dart';
import '../secondary/secondary_controller.dart';
import '../indicator/styles/indicator_styles.dart';

/// State and callbacks the drag engine reads from its host widget.
abstract class PullRefreshDragHost {
  BuildContext get context;
  bool get mounted;
  bool get hasRefreshCallback;
  bool get hasLoadCallback;
  bool get hasMore;
  PullRefreshController? get controller;
  bool get disableAnimations;
  PullRefreshSession resolveSession();
  PullRefreshIndicatorState indicatorState(bool isHeader);
  PullRefreshStyle styleFor(bool isHeader, PullRefreshIndicator indicator);
  bool alwaysShown(PullRefreshIndicator indicator);
  bool deferToDescendant(Widget widget, Axis axis);
  void onChanged();
  void onIndicatorChanged();
  void resetAutoLoad();
  void rescheduleAutoLoad();
  void consumeManualAutoLoad(Axis axis);
}

/// Owns the normal pull gesture, task lifecycle and spring retraction.
class PullRefreshDragEngine {
  PullRefreshDragEngine({
    required this.host,
    required TickerProvider vsync,
    required PullSecondaryController Function() secondary,
  }) : _secondary = secondary,
       _motion = PullMotion(vsync) {
    _indicatorListener = _notifyIndicatorChanged;
    _indicatorNotifier.addListener(_indicatorListener);
  }

  final PullRefreshDragHost host;
  final PullSecondaryController Function() _secondary;
  final PullMotion _motion;
  final _indicatorNotifier = PullRefreshIndicatorNotifier();
  final _gesture = PullGesture();
  late final VoidCallback _indicatorListener;
  var _chain = PullScrollChain();
  PullRefreshSession? _session;
  PullRefreshStyle? _settlingStyle;

  /// Finger distance beyond the boundary, after subtracting chain travel.
  double _distance = 0;
  bool _pullingHeader = true;
  double _releaseVelocity = 0;
  double _releaseOffset = 0;
  bool _headerStartedOnEdge = true;
  bool _footerStartedOnEdge = true;
  // True once the current gesture has accumulated pull distance for one edge.
  bool _pullEngaged = false;
  // True after the child drag was cancelled to stop reversed scrolling.
  bool _childScrollStopped = false;

  PullMotion get motion => _motion;
  PullRefreshIndicatorNotifier get indicatorNotifier => _indicatorNotifier;
  PullScrollChain get chain => _chain;
  PullRefreshSession get configuration => _session ?? host.resolveSession();
  bool get pullingHeader => _pullingHeader;
  double get distance => _distance;
  bool get busy => _indicatorNotifier.busy;

  /// A pull gesture owns the child until the pointer lifts.
  bool get pullGestureActive => _pullEngaged && _gesture.pointer != null;

  /// A pull gesture or task lifecycle still holds the child, including
  /// result dwell, ending hooks and retraction.
  bool get pullOrTaskActive =>
      _pullEngaged || _indicatorNotifier.phase != PullRefreshPhase.idle;
  double get releaseVelocity => _releaseVelocity;
  double get releaseOffset => _releaseOffset;
  PullRefreshStyle? get settlingStyle => _settlingStyle;
  bool get canLoad => host.hasMore && !_indicatorNotifier.noMore;
  double get axisSign => _axisSign;

  AxisDirection get _axisDirection => configuration.axisDirection;
  Axis get _axis => axisDirectionToAxis(_axisDirection);
  double get _axisSign =>
      _axisDirection == AxisDirection.down ||
          _axisDirection == AxisDirection.right
      ? 1
      : -1;
  double get _triggerDistance => configuration.threshold(_pullingHeader);
  PullRefreshIndicator _indicator(bool isHeader) =>
      configuration.indicator(isHeader);

  void adoptChain(PullScrollChain chain) => _chain = chain;

  Future<void> _settle(
    double visual,
    double content, {
    required bool isHeader,
  }) => _motion.settle(
    visual,
    content,
    disableAnimations: host.disableAnimations,
    maxOverOffset: configuration.physics.maxOffset(isHeader),
  );

  void _notifyIndicatorChanged() => host.onIndicatorChanged();

  void onPointerDown(PointerDownEvent event) {
    if (!_gesture.addPointer(event)) {
      if (_secondary().dragging) {
        _gesture.cancel();
        _secondary().endDrag(cancelled: true);
      } else {
        cancelDrag();
      }
      return;
    }
    if (event.buttons != kPrimaryButton) return;
    if (_secondary().openish) {
      final path = PullHitPath(host.context, event);
      final axis = _axis;
      final panelScrollable = path.scrollables.any(
        (scrollable) => axisDirectionToAxis(scrollable.axisDirection) == axis,
      );
      if (!path.allowsPull(axis) || panelScrollable) return;
      _secondary().startOpenDrag();
      _gesture.start(event);
      return;
    }
    if (busy) return;
    final path = PullHitPath(host.context, event);
    final configuration = host.resolveSession();
    final axis = axisDirectionToAxis(configuration.axisDirection);
    if (!path.allowsPull(axis) ||
        path.hasDescendant((widget) => host.deferToDescendant(widget, axis))) {
      return;
    }
    _session = configuration;
    _motion.configuration = configuration.physics;
    _indicatorNotifier.reset();
    if (busy) return;
    _pullEngaged = false;
    _childScrollStopped = false;
    final box = host.context.findRenderObject();
    _motion.start(
      box is RenderBox && box.hasSize
          ? math.max(
              1,
              _axis == Axis.vertical ? box.size.height : box.size.width,
            )
          : 1,
    );
    _motion.transitionStyle(
      _indicator(_pullingHeader).style,
      disableAnimations: host.disableAnimations,
      immediate:
          !_motion.visible && !host.alwaysShown(_indicator(_pullingHeader)),
    );
    _settlingStyle = null;
    _releaseVelocity = 0;
    _releaseOffset = 0;
    _gesture.start(event);
    _gesture.recordVisual(event.timeStamp, _motion.visual.value);
    _chain.capture(path, axis: _axis);
    _headerStartedOnEdge = _chain.availableDistance(_axisSign) <= 0;
    _footerStartedOnEdge = _chain.availableDistance(-_axisSign) <= 0;
  }

  bool _allowsPull(PullRefreshSession configuration, bool pullDown) {
    if (pullDown) {
      return configuration.onRefresh != null ||
          configuration.secondaryHeader != null;
    }
    return configuration.onLoad != null;
  }

  void _updateDrag(Duration timeStamp) {
    _motion.drag(
      _distance,
      movesContent: indicatorStyleLayout(
        _indicator(_pullingHeader).style,
      ).movesContent,
      maxOverOffset: configuration.physics.maxOffset(_pullingHeader),
    );
    _gesture.recordVisual(timeStamp, _motion.visual.value);
  }

  /// A reversed pull cancels the child's live drag so its content does not
  /// scroll at the same time; native overscroll settles back to the edge.
  void _stopChildScroll() {
    if (_childScrollStopped) return;
    _childScrollStopped = true;
    for (final position in _chain.positions) {
      if (!position.hasPixels) continue;
      position.hold(() {});
      if (position is ScrollPositionWithSingleContext) {
        position.goBallistic(0);
      }
    }
  }

  void onPointerMove(PointerMoveEvent event) {
    final physicalDelta = _gesture.delta(event, axis: _axis);
    final delta = physicalDelta * _axisSign;
    if (delta == 0) return;
    if (_secondary().dragging) {
      _secondary().dragBy(delta);
      return;
    }
    if (_distance > 0) {
      final change = _pullingHeader ? delta : -delta;
      if (change < 0) {
        _stopChildScroll();
        _distance = math.max(0, _distance + change);
        _updateDrag(event.timeStamp);
        _secondary().syncPreview(
          pullingHeader: _pullingHeader,
          distance: _distance,
        );
        host.onChanged();
        return;
      }
    }
    final pullDown = delta > 0;
    if (!_allowsPull(configuration, pullDown)) return;
    final indicator = _indicator(pullDown);
    if (indicator.triggerMode == PullRefreshTriggerMode.onEdge &&
        !(pullDown ? _headerStartedOnEdge : _footerStartedOnEdge)) {
      return;
    }
    // Listener runs before the pointer router moves the child scrollables.
    // Subtract the chain's remaining range once, not each layer's overscroll.
    final remaining = delta.abs() - _chain.availableDistance(physicalDelta);
    if (remaining <= 0) return;
    if (_pullingHeader != pullDown) {
      _motion.resetStart();
      _motion.transitionStyle(
        _indicator(pullDown).style,
        disableAnimations: host.disableAnimations,
        immediate: true,
      );
    }
    _pullingHeader = pullDown;
    final previous = _distance;
    _distance += remaining;
    if (previous == 0) _pullEngaged = true;
    final armed =
        previous < _triggerDistance &&
        _distance >= _triggerDistance &&
        (pullDown || canLoad);
    _updateDrag(event.timeStamp);
    _secondary().syncPreview(
      pullingHeader: _pullingHeader,
      distance: _distance,
    );
    host.onChanged();
    if (armed) playPullRefreshHaptic(indicator.haptic);
    if (indicator.triggerWhenReach &&
        _distance >= _triggerDistance &&
        (pullDown || canLoad)) {
      _releaseVelocity = _gesture.velocity;
      runTask(pullDown, fromGesture: true);
    }
  }

  void cancelDrag() {
    _gesture.cancel();
    _secondary().resetPreview();
    if (!_indicatorNotifier.busy) _returnToIdle();
  }

  /// Settles content and indicator back to zero and releases the session once
  /// the retraction finishes (unless a new gesture has taken over).
  Future<void> _returnToIdle() async {
    final session = _session;
    _indicatorNotifier.retract();
    if (_indicatorNotifier.busy || !identical(_session, session)) return;
    final indicator = _indicator(_pullingHeader);
    _settlingStyle = host.styleFor(_pullingHeader, indicator);
    if (host.alwaysShown(indicator)) {
      _settlingStyle = PullRefreshStyle.fixed;
      _motion.transitionStyle(
        PullRefreshStyle.fixed,
        disableAnimations: host.disableAnimations,
      );
    }
    _motion.resetStart();
    final retraction = _settle(0, 0, isHeader: _pullingHeader);
    _distance = 0;
    host.onChanged();
    await retraction;
    if (host.mounted &&
        !_indicatorNotifier.busy &&
        !_motion.visible &&
        _gesture.pointer == null &&
        identical(_session, session)) {
      _session = null;
      _pullEngaged = false;
      _childScrollStopped = false;
      _chain.clear();
      _indicatorNotifier.reset();
      host.onChanged();
      host.rescheduleAutoLoad();
    }
  }

  void onPointerUp(PointerUpEvent event) {
    if (!_gesture.removePointer(event.pointer)) return;
    if (_secondary().dragging) {
      _gesture.cancel();
      _secondary().endDrag();
      return;
    }
    if (_secondary().armedForRelease(
      pullingHeader: _pullingHeader,
      distance: _distance,
      configuration: configuration,
    )) {
      _gesture.recordVisual(event.timeStamp, _motion.visual.value);
      _secondary().openFromPull();
      return;
    }
    if (_distance >= _triggerDistance) {
      _gesture.recordVisual(event.timeStamp, _motion.visual.value);
      _releaseVelocity = _gesture.velocity;
      runTask(_pullingHeader, fromGesture: true);
    } else {
      cancelDrag();
    }
  }

  void onPointerCancel(PointerCancelEvent event) {
    if (!_gesture.removePointer(event.pointer)) return;
    if (_secondary().dragging) {
      _gesture.cancel();
      _secondary().endDrag(cancelled: true);
      return;
    }
    cancelDrag();
  }

  /// Runs one refresh/load lifecycle under the shared task lock, or returns
  /// immediately when the edge is disabled or another task is active.
  Future<void> runTask(
    bool pullDown, {
    bool fromGesture = false,
    bool fromAutoLoad = false,
  }) async {
    if (!host.mounted || _indicatorNotifier.busy || _secondary().active) {
      return;
    }
    if (!fromGesture &&
        ((pullDown ? !host.hasRefreshCallback : !host.hasLoadCallback) ||
            (!pullDown && !canLoad))) {
      return;
    }
    if (!fromGesture) {
      _session = host.resolveSession();
      _releaseVelocity = 0;
      if (!fromAutoLoad) _chain.clear();
    }
    final callback = configuration.callback(pullDown);
    if (callback == null ||
        (fromGesture &&
            (pullDown ? !host.hasRefreshCallback : !host.hasLoadCallback)) ||
        (!pullDown && !canLoad)) {
      cancelDrag();
      return;
    }
    _session ??= host.resolveSession();
    if (!pullDown && !fromAutoLoad) host.consumeManualAutoLoad(_axis);
    _motion.configuration = configuration.physics;
    _releaseOffset = _motion.visual.value;
    _gesture.cancel();
    _motion.resetStart();
    _distance = 0;
    _settlingStyle = null;
    _pullingHeader = pullDown;
    host.onChanged();
    final indicator = _indicator(pullDown);
    final controller = host.controller;
    final controlled =
        controller != null &&
        (pullDown
            ? controller.controlFinishRefresh
            : controller.controlFinishLoad);
    final externalFinish = controlled ? controller.armFinish(pullDown) : null;
    final lifecycle = _indicatorNotifier.run(
      isHeader: pullDown,
      indicator: indicator,
      task: callback,
      state: () => host.indicatorState(pullDown),
      externalFinish: externalFinish,
    );
    final style = host.styleFor(pullDown, indicator);
    _motion.transitionStyle(style, disableAnimations: host.disableAnimations);
    final holdExtent = indicator.extent + configuration.safeOffset(pullDown);
    _settle(
      holdExtent,
      indicatorStyleLayout(style).movesContent ? holdExtent : 0,
      isHeader: pullDown,
    );
    _settlingStyle = style;
    final session = _session;
    await lifecycle;
    controller?.clearFinish();
    if (host.mounted &&
        identical(_session, session) &&
        !_indicatorNotifier.busy) {
      if (pullDown && _indicatorNotifier.result == PullRefreshResult.success) {
        host.resetAutoLoad();
      }
      await _returnToIdle();
    }
  }

  /// Opens the secondary page from the idle/closing state when no task or
  /// pointer gesture is active.
  Future<void> openSecondary() async {
    if (!host.mounted ||
        configuration.secondaryHeader == null ||
        _indicatorNotifier.busy ||
        !_secondary().canOpenFromController ||
        _session != null ||
        _gesture.pointer != null) {
      return;
    }
    await _secondary().openFromController();
  }

  /// Closes the secondary page when it is open, opening or armed.
  Future<void> closeSecondary() async {
    if (!host.mounted) return;
    await _secondary().closeFromController();
  }

  void dispose() {
    _indicatorNotifier.removeListener(_indicatorListener);
    _indicatorNotifier.dispose();
    _motion.dispose();
  }
}
