import 'package:flutter/widgets.dart';

/// Whether the subtree contains no matching-axis scrollable with scroll range.
bool contentCannotScroll(
  BuildContext context, {
  required Axis axis,
  required bool Function(BuildContext) isOffstage,
}) {
  var canScroll = false;
  void visit(Element element) {
    if (canScroll) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      final scrollable = element.state as ScrollableState;
      if (!isOffstage(element) &&
          axisDirectionToAxis(scrollable.axisDirection) == axis) {
        final position = scrollable.position;
        if (position.hasContentDimensions &&
            position.maxScrollExtent > position.minScrollExtent) {
          canScroll = true;
          return;
        }
      }
    }
    element.visitChildElements(visit);
  }

  context.visitChildElements(visit);
  return !canScroll;
}

/// Probes [contentCannotScroll] after layout and reports visibility changes.
class PullContentEmptyProbe {
  PullContentEmptyProbe({required this.onChanged});

  final ValueChanged<bool> onChanged;
  bool _empty = true;
  bool _pending = false;

  /// True while the content is empty, static or shorter than the viewport.
  bool get empty => _empty;

  /// Probes after the next frame when [enabled], avoiding work when no
  /// indicator uses contentEmpty visibility.
  void schedule({
    required BuildContext Function() context,
    required Axis Function() axis,
    required bool Function(BuildContext) isOffstage,
    required bool Function() enabled,
  }) {
    if (_pending || !enabled()) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!enabled()) return;
      final target = context();
      if (!target.mounted) return;
      final next = contentCannotScroll(
        target,
        axis: axis(),
        isOffstage: isOffstage,
      );
      if (next != _empty) {
        _empty = next;
        onChanged(next);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
