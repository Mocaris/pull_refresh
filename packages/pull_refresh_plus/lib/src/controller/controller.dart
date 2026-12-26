import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

import '../indicator/indicator_state.dart';
import '../indicator/indicator_types.dart';

/// Controls one mounted PullRefresh; calls on an unbound controller do nothing.
class PullRefreshController extends ChangeNotifier {
  PullRefreshController({
    this.controlFinishRefresh = false,
    this.controlFinishLoad = false,
  });

  /// When true, onRefresh's return value is ignored and the task stays in
  /// [PullRefreshPhase.processing] until [finishRefresh] completes it.
  final bool controlFinishRefresh;

  /// When true, onLoad's return value is ignored and the task stays in
  /// [PullRefreshPhase.processing] until [finishLoad] completes it.
  final bool controlFinishLoad;

  Object? _owner;
  Future<void> Function(bool)? _run;
  VoidCallback? _resetNoMore;
  Future<void> Function()? _openSecondary;
  Future<void> Function()? _closeSecondary;
  PullRefreshIndicatorState? _headerState;
  PullRefreshIndicatorState? _footerState;
  Completer<PullRefreshResult>? _finish;
  bool _finishHeader = false;

  /// Latest published header snapshot, or null before layout/unbound.
  PullRefreshIndicatorState? get headerState => _headerState;

  /// Latest published footer snapshot, or null before layout/unbound.
  PullRefreshIndicatorState? get footerState => _footerState;

  /// Completes after the task, result animation and content retraction.
  Future<void> callRefresh() async => _run?.call(true);

  /// Starts a load task; completes after animation and retraction.
  Future<void> callLoad() async => _run?.call(false);

  /// Opens the configured header secondary page when idle.
  Future<void> openHeaderSecondary() async => _openSecondary?.call();

  /// Closes the header secondary page when open.
  Future<void> closeHeaderSecondary() async => _closeSecondary?.call();

  /// Clears result-driven noMore; the widget's hasMore remains authoritative.
  void resetNoMore() => _resetNoMore?.call();

  /// Completes a controlled refresh; no-op outside a controlled refresh task.
  void finishRefresh([PullRefreshResult result = PullRefreshResult.success]) =>
      _complete(true, result);

  /// Completes a controlled load; no-op outside a controlled load task.
  void finishLoad([PullRefreshResult result = PullRefreshResult.success]) =>
      _complete(false, result);

  void _complete(bool isHeader, PullRefreshResult result) {
    final pending = _finish;
    if (pending == null || _finishHeader != isHeader || pending.isCompleted) {
      return;
    }
    _finish = null;
    pending.complete(result);
  }

  // Binding is owned by PullRefresh, not application code.
  @internal
  void bind(
    Object owner,
    Future<void> Function(bool) run,
    VoidCallback reset, {
    Future<void> Function()? openSecondary,
    Future<void> Function()? closeSecondary,
  }) {
    if (_owner != null && !identical(_owner, owner)) {
      throw StateError(
        'A PullRefreshController can only bind one PullRefresh.',
      );
    }
    _owner = owner;
    _run = run;
    _resetNoMore = reset;
    _openSecondary = openSecondary;
    _closeSecondary = closeSecondary;
  }

  /// Registers a controlled task and returns its result future.
  @internal
  Future<PullRefreshResult> armFinish(bool isHeader) {
    _finishHeader = isHeader;
    _finish = Completer<PullRefreshResult>();
    return _finish!.future;
  }

  /// Drops a finished or cancelled controlled task's pending completer.
  @internal
  void clearFinish() => _finish = null;

  /// Completes a pending controlled task with none so a disposed run returns.
  @internal
  void abortFinish() {
    final pending = _finish;
    _finish = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(PullRefreshResult.none);
    }
  }

  @internal
  void unbind(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _run = null;
    _resetNoMore = null;
    _openSecondary = null;
    _closeSecondary = null;
    _headerState = _footerState = null;
    abortFinish();
  }

  /// Compares the fields that can change what controller listeners observe.
  bool _same(PullRefreshIndicatorState? a, PullRefreshIndicatorState b) =>
      a != null &&
      a.noMore == b.noMore &&
      a.result == b.result &&
      a.phase == b.phase &&
      a.axisDirection == b.axisDirection &&
      a.offset == b.offset &&
      a.visualOffset == b.visualOffset &&
      a.triggerDistance == b.triggerDistance &&
      a.releaseOffset == b.releaseOffset &&
      a.velocity == b.velocity &&
      a.disableAnimations == b.disableAnimations &&
      a.labelBuilder == b.labelBuilder &&
      a.localizations == b.localizations &&
      a.safeOffset == b.safeOffset &&
      a.viewportDimension == b.viewportDimension;

  @internal
  void update(
    Object owner,
    PullRefreshIndicatorState header,
    PullRefreshIndicatorState footer,
  ) {
    if (!identical(_owner, owner)) return;
    final changed =
        !_same(_headerState, header) || !_same(_footerState, footer);
    _headerState = header;
    _footerState = footer;
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    abortFinish();
    _owner = null;
    _run = null;
    _resetNoMore = null;
    _openSecondary = null;
    _closeSecondary = null;
    _headerState = _footerState = null;
    super.dispose();
  }
}
