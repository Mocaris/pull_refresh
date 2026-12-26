import 'package:flutter/widgets.dart';

import 'indicator.dart';

/// Runs one header/footer lifecycle under a shared task lock.
class PullRefreshIndicatorNotifier extends ChangeNotifier {
  bool _disposed = false;
  // A completed none task and a cancelled gesture both retract without a result.
  bool _hasTask = false;
  PullRefreshResult _result = PullRefreshResult.none;
  PullRefreshPhase _phase = PullRefreshPhase.idle;
  bool _noMore = false;

  bool get busy => switch (_phase) {
    PullRefreshPhase.ready ||
    PullRefreshPhase.processing ||
    PullRefreshPhase.result ||
    PullRefreshPhase.ending => true,
    _ => false,
  };
  PullRefreshResult get result => _result;
  bool get hasTask => _hasTask;
  PullRefreshPhase get phase => _phase;
  bool get noMore => _noMore;

  void resetNoMore() {
    if (_disposed || (!_noMore && _result != PullRefreshResult.noMore)) return;
    _noMore = false;
    if (_result == PullRefreshResult.noMore) _result = PullRefreshResult.none;
    notifyListeners();
  }

  /// Clears an in-progress gesture/task result when idle.
  void reset() {
    if (busy ||
        _disposed ||
        (_phase == PullRefreshPhase.idle &&
            _result == PullRefreshResult.none)) {
      return;
    }
    _result = PullRefreshResult.none;
    _hasTask = false;
    _phase = PullRefreshPhase.idle;
    notifyListeners();
  }

  void _update(PullRefreshPhase phase) {
    _phase = phase;
    notifyListeners();
  }

  /// Moves the lifecycle to retracting unless a task is busy or already there.
  void retract() {
    if (busy || _disposed || _phase == PullRefreshPhase.retracting) return;
    _update(PullRefreshPhase.retracting);
  }

  void _report(Object error, StackTrace stack, String phase, bool isHeader) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'refresh',
        context: ErrorDescription(
          'while $phase for ${isHeader ? 'refreshing' : 'loading'}',
        ),
      ),
    );
  }

  void _diagnoseResult(Object? value, bool isHeader) {
    assert(() {
      final callback = isHeader ? 'onRefresh' : 'onLoad';
      if (value != null && value is! PullRefreshResult) {
        debugPrint(
          'PullRefresh.$callback returned ${value.runtimeType}; expected '
          'PullRefreshResult or void/null. The legacy return is treated as '
          'success. Return PullRefreshResult.failure for a business failure.',
        );
      } else if (isHeader && value == PullRefreshResult.noMore) {
        debugPrint(
          'PullRefresh.onRefresh returned PullRefreshResult.noMore; '
          'noMore is only supported by onLoad and is treated as failure.',
        );
      }
      return true;
    }());
  }

  PullRefreshResult _normalize(Object? value, bool isHeader) => switch (value) {
    PullRefreshResult.none => PullRefreshResult.none,
    PullRefreshResult.failure => PullRefreshResult.failure,
    PullRefreshResult.noMore =>
      isHeader ? PullRefreshResult.failure : PullRefreshResult.noMore,
    _ => PullRefreshResult.success,
  };

  /// Runs one task lifecycle: onStart, callback, result dwell, onEnd, then
  /// retracting. Errors are reported and converted to failure results.
  Future<void> run({
    required bool isHeader,
    required PullRefreshIndicator indicator,
    required PullRefreshCallback task,
    required PullRefreshIndicatorState Function() state,
    Future<PullRefreshResult>? externalFinish,
  }) async {
    if (busy || _disposed) return;
    _hasTask = true;
    _result = PullRefreshResult.none;
    _update(PullRefreshPhase.ready);
    var result = PullRefreshResult.none;
    var phase = 'running the start animation';
    try {
      await indicator.onStart(state());
      if (_disposed) return;
      _update(PullRefreshPhase.processing);
      phase = 'running the task';
      final value = await task();
      if (_disposed) return;
      if (externalFinish == null) {
        _diagnoseResult(value, isHeader);
      }
      result = _normalize(
        externalFinish == null ? value : await externalFinish,
        isHeader,
      );
      if (_disposed) return;
      if (!isHeader && result == PullRefreshResult.noMore) _noMore = true;
      if (isHeader && result == PullRefreshResult.success) _noMore = false;
    } catch (error, stack) {
      if (_disposed) return;
      result = PullRefreshResult.failure;
      _report(error, stack, phase, isHeader);
    }
    if (_disposed) return;
    _result = result;
    _update(PullRefreshPhase.result);
    if (indicator.completeDuration > Duration.zero) {
      await Future<void>.delayed(indicator.completeDuration);
    }
    if (_disposed) return;
    _update(PullRefreshPhase.ending);
    // Mount the ending frame before starting its awaited animation hook.
    await WidgetsBinding.instance.endOfFrame;
    if (_disposed) return;
    try {
      await indicator.onEnd(state());
    } catch (error, stack) {
      if (_disposed) return;
      _result = PullRefreshResult.failure;
      _update(PullRefreshPhase.ending);
      _report(error, stack, 'running the end animation', isHeader);
    }
    if (_disposed) return;
    _update(PullRefreshPhase.retracting);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
