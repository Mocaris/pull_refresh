import 'dart:math' as math;

import 'indicator_style_layout.dart';

/// Follows the content until fully revealed, then stays at the edge.
class UnFollowIndicatorLayout extends IndicatorStyleLayout {
  const UnFollowIndicatorLayout();

  @override
  bool get movesContent => true;

  @override
  IndicatorGeometry geometry(double offset, double extent) =>
      (position: math.min(0, offset - extent), extent: extent);
}
