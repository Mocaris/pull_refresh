import 'dart:math' as math;

import '../indicator/indicator.dart';
import '../indicator/indicator_layout.dart';
import '../indicator/indicator_notifier.dart';
import 'pull_session.dart';
import '../indicator/styles/indicator_styles.dart';

/// Read-only inputs needed to derive indicator presentation for one frame.
abstract interface class PullRefreshPresentationSource {
  /// Lifecycle notifier owning phase, result and noMore state.
  PullRefreshIndicatorNotifier get notifier;

  /// Frozen active session or the cached idle configuration.
  PullRefreshSession get configuration;

  /// Edge currently being pulled (header when true).
  bool get pullingHeader;
  double get distance;
  bool get busy;
  bool get canLoad;
  double get releaseVelocity;
  double get releaseOffset;
  double get viewportDimension;
  double get visualOffset;
  bool get disableAnimations;
  bool get contentEmpty;
  bool get secondaryActive;
  bool get motionVisible;
  PullRefreshStyle? get settlingStyle;

  /// Indicator geometry blended across motion styles for this frame.
  IndicatorGeometry indicatorGeometry(double offset, double extent);
}

/// Derives indicator states, motion styles and presentation from live state.
class PullRefreshPresenter {
  PullRefreshPresenter(this._source);

  final PullRefreshPresentationSource _source;

  /// True while the indicator must remain visible regardless of its visibility
  /// mode (always, or contentEmpty with non-scrollable content).
  bool alwaysShown(PullRefreshIndicator indicator) =>
      indicator.visibility == PullRefreshVisibility.always ||
      (indicator.visibility == PullRefreshVisibility.contentEmpty &&
          _source.contentEmpty);

  /// Builds the immutable indicator state exposed to builders and controllers.
  PullRefreshIndicatorState indicatorState(bool isHeader) {
    final configuration = _source.configuration;
    final indicator = configuration.indicator(isHeader);
    final active = isHeader == _source.pullingHeader;
    final busy = _source.busy;
    var phase = active ? _source.notifier.phase : PullRefreshPhase.idle;
    if (active && phase == PullRefreshPhase.idle && _source.distance > 0) {
      phase = _source.distance >= configuration.threshold(isHeader)
          ? PullRefreshPhase.armed
          : PullRefreshPhase.drag;
    }
    var result = !isHeader && _source.notifier.noMore
        ? PullRefreshResult.noMore
        : PullRefreshResult.none;
    if (active && _source.notifier.result != PullRefreshResult.none) {
      result = _source.notifier.result;
    }
    return PullRefreshIndicatorState(
      isHeader: isHeader,
      axisDirection: configuration.axisDirection,
      disableAnimations: _source.disableAnimations,
      velocity: _source.releaseVelocity,
      safeOffset: configuration.safeOffset(isHeader),
      viewportDimension: _source.viewportDimension,
      releaseOffset: active && busy ? _source.releaseOffset : null,
      phase: phase,
      noMore: !isHeader && !_source.canLoad,
      labelBuilder: configuration.labelBuilder,
      localizations: configuration.localizations,
      result: result,
      offset: active ? (busy ? indicator.extent : _source.distance) : 0,
      visualOffset: active ? _source.visualOffset : 0,
      triggerDistance: configuration.threshold(isHeader),
    );
  }

  /// Resolves the current motion style for one edge during drag/task phases.
  PullRefreshStyle style(bool isHeader, PullRefreshIndicator indicator) {
    final busy = _source.busy;
    if (isHeader != _source.pullingHeader ||
        (!busy && _source.distance == 0 && !_source.motionVisible)) {
      return PullRefreshStyle.fixed;
    }
    return busy
        ? indicator.processingStyle ?? indicator.style
        : _source.settlingStyle ?? indicator.style;
  }

  /// Resolves visibility, geometry and layer for one indicator this frame.
  IndicatorPresentation presentation(bool isHeader, double nativeOverscroll) {
    final configuration = _source.configuration;
    final indicator = configuration.indicator(isHeader);
    final state = indicatorState(isHeader);
    final selected = isHeader == _source.pullingHeader;
    final busy = _source.busy;
    final active =
        selected && (_source.distance > 0 || busy || _source.motionVisible);
    final layout = indicatorStyleLayout(style(isHeader, indicator));
    final offset = math.max(
      state.visualOffset,
      selected ? nativeOverscroll : 0.0,
    );
    final dragVisible =
        active &&
        (busy ||
            indicator.keepVisibleDuringRetraction ||
            layout.showDuringDrag(_source.distance));
    return (
      indicator: indicator,
      state: state,
      layout: layout,
      geometry: active
          ? _source.indicatorGeometry(offset, indicator.layoutExtent(state))
          : layout.geometry(0, indicator.extent),
      behindContent: indicator.position == IndicatorPosition.behind,
      visible:
          !_source.secondaryActive &&
          indicator.position != IndicatorPosition.custom &&
          configuration.callback(isHeader) != null &&
          switch (indicator.visibility) {
            PullRefreshVisibility.hidden => false,
            PullRefreshVisibility.always => true,
            PullRefreshVisibility.contentEmpty =>
              alwaysShown(indicator) || dragVisible,
            PullRefreshVisibility.processing =>
              selected &&
                  (busy ||
                      (indicator.keepVisibleDuringRetraction &&
                          _source.notifier.hasTask &&
                          state.phase == PullRefreshPhase.retracting &&
                          _source.motionVisible)),
            PullRefreshVisibility.onDrag => dragVisible,
          },
    );
  }
}
