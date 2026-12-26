import 'package:flutter/widgets.dart';

/// Refreshes the host after the NestedScrollView overlap handle updates.
class PullOverlapWatcher {
  PullOverlapWatcher({required this.onChanged});

  final VoidCallback onChanged;
  SliverOverlapAbsorberHandle? _handle;
  double? _extent;
  bool _pending = false;

  /// Attaches to [handle] and forgets any previous handle's listener.
  void watch(SliverOverlapAbsorberHandle? handle) {
    if (_handle != handle) {
      _handle?.removeListener(_onHandleChanged);
      _handle = handle;
      handle?.addListener(_onHandleChanged);
    }
    _extent = handle?.layoutExtent;
  }

  void _onHandleChanged() {
    if (_pending) return;
    _pending = true;
    // The handle notifies before layout computes its new extent.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (_extent != _handle?.layoutExtent) onChanged();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Detaches from the observed overlap handle.
  void dispose() => _handle?.removeListener(_onHandleChanged);
}
