import 'package:flutter/widgets.dart';

import 'controller.dart';
import '../indicator/indicator_state.dart';

/// Header and footer state snapshots published to a controller.
typedef PullRefreshStateSnapshot = ({
  PullRefreshIndicatorState header,
  PullRefreshIndicatorState footer,
});

/// Binds one [PullRefreshController] and publishes endpoint snapshots to it.
class PullRefreshControllerBridge {
  PullRefreshControllerBridge({
    required Future<void> Function(bool isHeader) run,
    required VoidCallback resetNoMore,
    required Future<void> Function() openSecondary,
    required Future<void> Function() closeSecondary,
    required PullRefreshStateSnapshot Function() snapshot,
  }) : _run = run,
       _resetNoMore = resetNoMore,
       _openSecondary = openSecondary,
       _closeSecondary = closeSecondary,
       _snapshot = snapshot;

  final Future<void> Function(bool isHeader) _run;
  final VoidCallback _resetNoMore;
  final Future<void> Function() _openSecondary;
  final Future<void> Function() _closeSecondary;
  final PullRefreshStateSnapshot Function() _snapshot;

  State? _owner;
  PullRefreshController? _controller;
  bool _pending = false;

  void bind(State owner, PullRefreshController? controller) {
    _owner = owner;
    _controller = controller;
    controller?.bind(
      owner,
      _run,
      _resetNoMore,
      openSecondary: _openSecondary,
      closeSecondary: _closeSecondary,
    );
  }

  void unbind(State owner) {
    _controller?.unbind(owner);
    _controller = null;
    _owner = null;
  }

  /// Publishes after the current frame; used from build without notifying
  /// listeners synchronously during layout.
  void schedulePublish() {
    if (_pending || _controller == null) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (_owner?.mounted ?? false) publishNow();
    });
  }

  /// Publishes lifecycle transitions immediately, including synchronous results.
  void publishNow() {
    final controller = _controller;
    final owner = _owner;
    if (controller == null || owner == null) return;
    final snapshot = _snapshot();
    controller.update(owner, snapshot.header, snapshot.footer);
  }
}
