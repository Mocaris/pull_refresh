import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../scroll/scroll_context.dart';
import 'pull_hit_path.dart';

/// Only matching-axis scrollables on the current pointer's hit path participate,
/// plus the active inner positions of any [NestedScrollView] on that path.
class PullScrollChain {
  final List<ScrollableState> _scrollables = [];

  Iterable<ScrollPosition> get positions =>
      _scrollables.where((s) => s.mounted).map((s) => s.position);

  /// Captures the hit path scrollables plus active NestedScrollView inners.
  void capture(PullHitPath path, {required Axis axis}) {
    final scrollables = <ScrollableState>[];
    final seen = <ScrollableState>{};
    void add(ScrollableState scrollable) {
      if (scrollable.mounted &&
          axisDirectionToAxis(scrollable.position.axisDirection) == axis &&
          seen.add(scrollable)) {
        scrollables.add(scrollable);
      }
    }

    for (final scrollable in path.scrollables) {
      add(scrollable);
    }
    final nestedStates = <NestedScrollViewState>{};
    for (final scrollable in path.scrollables) {
      final nested = scrollable.context
          .findAncestorStateOfType<NestedScrollViewState>();
      if (nested != null) nestedStates.add(nested);
    }
    for (final nested in nestedStates) {
      if (!nested.mounted || nested.widget.scrollDirection != axis) continue;
      // NestedScrollView routes header drags to its active inner positions,
      // which are not on the hit path when the pointer starts on the header.
      for (final position in nested.innerController.positions) {
        final context = position.context;
        if (context is! ScrollableState || !context.mounted) continue;
        if (axisDirectionToAxis(context.position.axisDirection) != axis) {
          continue;
        }
        if (isOffstageContext(context.context)) continue;
        final box = context.context.findRenderObject();
        if (box is RenderBox) {
          if (!box.hasSize) continue;
          // Kept-alive TabBarView/PageView pages stay attached but are not laid
          // out on the active page, so their global transform is non-finite.
          if (!box.localToGlobal(Offset.zero).isFinite) continue;
        }
        add(context);
      }
    }
    _scrollables
      ..clear()
      ..addAll(scrollables);
  }

  /// Captures same-axis scrollables from [context]'s ancestors (auto-load).
  void captureContext(BuildContext context, {required Axis axis}) {
    final scrollables = <ScrollableState>[];
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        final state = element.state as ScrollableState;
        if (state.position.axis == axis) scrollables.add(state);
      }
      return true;
    });
    _scrollables
      ..clear()
      ..addAll(scrollables);
  }

  /// Clears the captured scroll positions.
  void clear() => _scrollables.clear();

  /// Resolves NestedScrollView overlap geometry for this context and axis.
  ({SliverOverlapAbsorberHandle? handle, bool leading}) nestedOverlap(
    BuildContext context,
    Axis axis,
  ) {
    final nested = context.findAncestorStateOfType<NestedScrollViewState>();
    if (nested == null || nested.widget.scrollDirection != axis) {
      return (handle: null, leading: true);
    }
    final direction = getAxisDirectionFromAxisReverseAndDirectionality(
      context,
      axis,
      nested.widget.reverse,
    );
    return (
      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
      leading:
          direction == AxisDirection.down || direction == AxisDirection.right,
    );
  }

  /// Returns how far the captured chain can move towards the requested edge
  /// before the pull distance may start accumulating.
  double availableDistance(double delta, {bool userOffset = true}) {
    double distance = 0;
    for (final scrollable in _scrollables) {
      // A replaced/disposed scrollable invalidates this gesture's boundary.
      if (!scrollable.mounted) return double.infinity;
      final position = scrollable.position;
      if (!position.hasContentDimensions) return double.infinity;
      if (userOffset && !position.physics.shouldAcceptUserOffset(position)) {
        continue;
      }
      final towardsMin =
          (delta > 0) ==
          (position.axisDirection == AxisDirection.down ||
              position.axisDirection == AxisDirection.right);
      distance += math.max(
        0,
        towardsMin
            ? position.pixels - position.minScrollExtent
            : position.maxScrollExtent - position.pixels,
      );
    }
    return distance;
  }

  /// Sum of native overscroll beyond the edge along the requested side.
  double overscroll(bool forward) =>
      _scrollables.where((s) => s.mounted).fold<double>(0, (total, scrollable) {
        final position = scrollable.position;
        if (!position.hasContentDimensions) return total;
        final towardsMin =
            forward ==
            (position.axisDirection == AxisDirection.down ||
                position.axisDirection == AxisDirection.right);
        return total +
            math.max(
              0,
              towardsMin
                  ? position.minScrollExtent - position.pixels
                  : position.pixels - position.maxScrollExtent,
            );
      });
}
