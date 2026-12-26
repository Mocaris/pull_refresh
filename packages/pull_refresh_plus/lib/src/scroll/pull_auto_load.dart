import 'package:flutter/widgets.dart';

import '../gesture/scroll_chain.dart';

/// Latches one load per boundary entry or content extent change.
class PullAutoLoad {
  ScrollPosition? _position;
  double? _extent;
  bool _entered = false;
  bool _consumeNext = false;

  /// Records a manual load boundary entry so auto load does not repeat it.
  void consume(ScrollPosition? position) {
    _consumeNext = position == null || !position.hasContentDimensions;
    if (!_consumeNext && position != null) {
      _position = position;
      _extent = position.maxScrollExtent;
      _entered = true;
    }
  }

  void reset() {
    _entered = false;
    _consumeNext = false;
  }

  /// Returns true once per boundary entry while loading is available.
  bool shouldLoad({
    required ScrollPosition position,
    required double remaining,
    required double threshold,
    required bool available,
  }) {
    if (_consumeNext) {
      _consumeNext = false;
      consume(position);
    }
    if (!identical(position, _position) ||
        _extent != position.maxScrollExtent) {
      _position = position;
      _extent = position.maxScrollExtent;
      _entered = false;
    }
    if (remaining > threshold) {
      _entered = false;
      return false;
    }
    if (_entered || !available) return false;
    _entered = true;
    return true;
  }
}

/// Read-only view of the PullRefresh state needed for automatic loading.
abstract class PullAutoLoadHost {
  BuildContext get context;
  Axis get scrollDirection;
  double? get autoLoadDistance;
  Axis get scrollAxis;
  double get scrollAxisSign;
  bool get busy;
  bool get canLoad;
  bool get motionVisible;
  bool get hasLoadCallback;
  bool get mounted;
  bool ownsScrollContext(BuildContext context);
  bool isOffstage(BuildContext context);
  void setAutoLoadChain(PullScrollChain chain);
  void runAutoLoadTask();
}

/// Observes scrollable contexts and requests automatic loads near the end.
class PullAutoLoadController {
  PullAutoLoadController(this._host);

  final PullAutoLoadHost _host;
  final _autoLoad = PullAutoLoad();
  BuildContext? _context;
  bool _pending = false;

  /// Clears the last boundary latch; next entry may load again.
  void reset() => _autoLoad.reset();

  /// Re-evaluates the last observed context after settings change.
  void reschedule() => _schedule();

  /// Observes scroll notifications and schedules an automatic load check.
  void handleScroll(BuildContext? scrollContext, Axis axis) {
    final host = _host;
    if (host.autoLoadDistance == null ||
        scrollContext == null ||
        axis != host.scrollDirection ||
        !host.ownsScrollContext(scrollContext)) {
      return;
    }
    if (host.isOffstage(scrollContext)) return;
    final loadable = !host.busy && host.canLoad && host.hasLoadCallback;
    final nested = scrollContext
        .findAncestorStateOfType<NestedScrollViewState>();
    final scrollable = Scrollable.maybeOf(scrollContext, axis: axis);
    if (nested != null &&
        nested.widget.scrollDirection == axis &&
        nested.outerController.hasClients &&
        identical(scrollable?.position, nested.outerController.position)) {
      // An outer notification alone says nothing about the active inner's end.
      if (loadable) _schedule();
      return;
    }
    _context = scrollContext;
    if (loadable) _schedule();
  }

  /// Manual loads consume the same boundary entry as automatic loads.
  void consumeManual(Axis axis) {
    final scrollContext = _context;
    final chain = PullScrollChain();
    if (scrollContext != null && scrollContext.mounted) {
      chain.captureContext(scrollContext, axis: axis);
    }
    final positions = chain.positions;
    _autoLoad.consume(positions.isEmpty ? null : positions.first);
  }

  void _schedule() {
    final host = _host;
    if (_pending ||
        host.autoLoadDistance == null ||
        _context == null ||
        host.busy ||
        !host.canLoad ||
        !host.hasLoadCallback) {
      return;
    }
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      final scrollContext = _context;
      if (!host.mounted ||
          scrollContext == null ||
          !scrollContext.mounted ||
          host.autoLoadDistance == null ||
          host.busy ||
          !host.canLoad ||
          !host.hasLoadCallback ||
          host.isOffstage(scrollContext) ||
          !host.ownsScrollContext(scrollContext)) {
        return;
      }
      final scrollBox = scrollContext.findRenderObject();
      final box = host.context.findRenderObject();
      if (scrollBox is! RenderBox ||
          box is! RenderBox ||
          !scrollBox.hasSize ||
          !box.hasSize ||
          !(scrollBox.localToGlobal(Offset.zero) & scrollBox.size).overlaps(
            box.localToGlobal(Offset.zero) & box.size,
          )) {
        return;
      }
      final chain = PullScrollChain()
        ..captureContext(scrollContext, axis: host.scrollAxis);
      final positions = chain.positions;
      if (positions.isEmpty || positions.any((p) => !p.hasContentDimensions)) {
        return;
      }
      final position = positions.first;
      final remaining = chain.availableDistance(
        -host.scrollAxisSign,
        userOffset: false,
      );
      if (_autoLoad.shouldLoad(
        position: position,
        remaining: remaining,
        threshold: host.autoLoadDistance!,
        available:
            !host.busy &&
            host.canLoad &&
            host.hasLoadCallback &&
            !host.motionVisible,
      )) {
        host.setAutoLoadChain(chain);
        host.runAutoLoadTask();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
