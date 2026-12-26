import 'indicator_style_layout.dart';

/// Moves the indicator together with the pulled content.
class FollowIndicatorLayout extends IndicatorStyleLayout {
  const FollowIndicatorLayout();

  @override
  bool get movesContent => true;

  @override
  IndicatorGeometry geometry(double offset, double extent) =>
      (position: offset - extent, extent: extent);
}
