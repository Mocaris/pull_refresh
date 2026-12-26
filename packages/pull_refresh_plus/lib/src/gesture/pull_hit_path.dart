import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'pull_child_scroll_lock.dart';

/// Excludes an interactive region from pull gestures, including custom
/// recognizers and the open secondary panel's drag-to-close gesture.
class PullRefreshIgnore extends StatelessWidget {
  const PullRefreshIgnore({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, child: child);
}

/// One hit-test snapshot shared by gesture ownership and scroll-chain capture.
class PullHitPath {
  PullHitPath(BuildContext context, PointerDownEvent event) {
    final result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, event.position, event.viewId);
    final objects = <RenderObject>{};
    for (final entry in result.path) {
      if (entry.target case final RenderObject target) {
        RenderObject? object = target;
        while (object != null && objects.add(object)) {
          object = object.parent;
        }
      }
    }
    void collect(Element element) {
      if (objects.contains(element.findRenderObject())) elements.add(element);
    }

    void visit(Element element) {
      if (element.widget is PullChildScrollBlocker) return;
      if (element is RenderObjectElement &&
          !objects.contains(element.renderObject)) {
        return;
      }
      collect(element);
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    _descendantCount = elements.length;
    context.visitAncestorElements((element) {
      collect(element);
      return true;
    });
  }

  /// Snapshot of hit-test elements before reading mutable state.
  final List<Element> elements = [];
  late final int _descendantCount;

  /// True when any hit-test element is a descendant of this widget.
  bool hasDescendant(bool Function(Widget) matches) =>
      elements.take(_descendantCount).any((element) => matches(element.widget));

  /// Same-axis and cross-axis scrollables that participated in the hit test.
  late final List<ScrollableState> scrollables = elements
      .whereType<StatefulElement>()
      .map((element) => element.state)
      .whereType<ScrollableState>()
      .toList(growable: false);

  /// Whether the pull gesture may own this pointer path for [axis].
  bool allowsPull(Axis axis) {
    if (elements.any((element) => element.widget is PullRefreshIgnore)) {
      return false;
    }
    final scrollDetectors = {
      for (final scrollable in scrollables)
        scrollable.position.context.notificationContext,
    };
    for (final element in elements) {
      final widget = element.widget;
      if (widget is! RawGestureDetector || scrollDetectors.contains(element)) {
        continue;
      }
      final gestures = widget.gestures;
      // Custom recognizer subclasses can opt out with PullRefreshIgnore.
      if (gestures.containsKey(PanGestureRecognizer) ||
          gestures.containsKey(ScaleGestureRecognizer) ||
          gestures.containsKey(ImmediateMultiDragGestureRecognizer) ||
          gestures.containsKey(DelayedMultiDragGestureRecognizer) ||
          gestures.containsKey(
            axis == Axis.vertical
                ? VerticalDragGestureRecognizer
                : HorizontalDragGestureRecognizer,
          ) ||
          gestures.containsKey(
            axis == Axis.vertical
                ? VerticalMultiDragGestureRecognizer
                : HorizontalMultiDragGestureRecognizer,
          )) {
        return false;
      }
    }
    return true;
  }
}
